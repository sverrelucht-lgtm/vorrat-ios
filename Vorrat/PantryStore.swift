import Foundation
import Combine
import UserNotifications

struct ProductMapping: Codable, Equatable {
    var name: String
    var category: String
}

struct PantryItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var barcode: String
    var category: String
    var quantity: Int
    var minimumQuantity: Int
    var autoAddToShoppingList: Bool
    var expiresAt: Date?

    init(id: UUID = UUID(), name: String, barcode: String, category: String, quantity: Int, minimumQuantity: Int = 0, autoAddToShoppingList: Bool = false, expiresAt: Date? = nil) {
        self.id = id
        self.name = name
        self.barcode = barcode
        self.category = category
        self.quantity = quantity
        self.minimumQuantity = minimumQuantity
        self.autoAddToShoppingList = autoAddToShoppingList
        self.expiresAt = expiresAt
    }

    enum CodingKeys: String, CodingKey { case id, name, barcode, category, quantity, qty, minimumQuantity, autoAddToShoppingList, expiresAt }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? values.decode(UUID.self, forKey: .id)) ?? UUID()
        name = try values.decode(String.self, forKey: .name)
        barcode = (try? values.decode(String.self, forKey: .barcode)) ?? ""
        category = (try? values.decode(String.self, forKey: .category)) ?? "Sonstiges"
        quantity = (try? values.decode(Int.self, forKey: .quantity)) ?? (try? values.decode(Int.self, forKey: .qty)) ?? 1
        minimumQuantity = (try? values.decode(Int.self, forKey: .minimumQuantity)) ?? 0
        autoAddToShoppingList = (try? values.decode(Bool.self, forKey: .autoAddToShoppingList)) ?? false
        if let seconds = try? values.decode(Double.self, forKey: .expiresAt) { expiresAt = Date(timeIntervalSince1970: seconds) }
        else { expiresAt = try? values.decode(Date.self, forKey: .expiresAt) }
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(id, forKey: .id)
        try values.encode(name, forKey: .name)
        try values.encode(barcode, forKey: .barcode)
        try values.encode(category, forKey: .category)
        try values.encode(quantity, forKey: .quantity)
        try values.encode(minimumQuantity, forKey: .minimumQuantity)
        try values.encode(autoAddToShoppingList, forKey: .autoAddToShoppingList)
        try values.encodeIfPresent(expiresAt, forKey: .expiresAt)
    }

    var symbol: String {
        switch category {
        case "Obst & Gemüse": return "carrot.fill"
        case "Getreide & Pasta": return "takeoutbag.and.cup.and.straw.fill"
        case "Konserven": return "shippingbox.fill"
        case "Milchprodukte": return "waterbottle.fill"
        case "Getränke": return "cup.and.saucer.fill"
        case "Snacks": return "birthday.cake.fill"
        case "Backen": return "birthday.cake"
        case "Gewürze": return "leaf.fill"
        default: return "basket.fill"
        }
    }
}

@MainActor
final class PantryStore: ObservableObject {
    @Published private(set) var items: [PantryItem] = []
    @Published private(set) var productMappings: [String: ProductMapping] = [:]
    private let storageKey = "vorrat.pantry.v1"
    private let mappingsStorageKey = "vorrat.product-mappings.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([PantryItem].self, from: data) { items = saved }
        if let mappingData = UserDefaults.standard.data(forKey: mappingsStorageKey),
           let mappings = try? JSONDecoder().decode([String: ProductMapping].self, from: mappingData) {
            productMappings = mappings
        }
    }

    var totalQuantity: Int { items.reduce(0) { $0 + $1.quantity } }

    func item(for barcode: String) -> PantryItem? {
        items.first { !$0.barcode.isEmpty && $0.barcode == barcode }
    }

    func add(name: String, barcode: String, category: String, quantity: Int, minimumQuantity: Int? = nil, autoAddToShoppingList: Bool? = nil, expiresAt: Date? = nil) {
        if let index = items.firstIndex(where: { !$0.barcode.isEmpty && $0.barcode == barcode }) {
            items[index].quantity += quantity
            if let minimumQuantity { items[index].minimumQuantity = minimumQuantity }
            if let autoAddToShoppingList { items[index].autoAddToShoppingList = autoAddToShoppingList }
            items[index].expiresAt = expiresAt
        } else {
            items.insert(PantryItem(name: name, barcode: barcode, category: category, quantity: quantity, minimumQuantity: minimumQuantity ?? 0, autoAddToShoppingList: autoAddToShoppingList ?? false, expiresAt: expiresAt), at: 0)
        }
        persist()
    }

    func mapping(for barcode: String) -> ProductMapping? { productMappings[barcode] }

    func rememberMapping(barcode: String, name: String, category: String) {
        guard (8...14).contains(barcode.count), barcode.allSatisfy(\.isNumber) else { return }
        productMappings[barcode] = ProductMapping(name: name, category: category)
        if let data = try? JSONEncoder().encode(productMappings) { UserDefaults.standard.set(data, forKey: mappingsStorageKey) }
    }

    func replaceMappings(with mappings: [String: ProductMapping]) {
        guard productMappings != mappings else { return }
        productMappings = mappings
        if let data = try? JSONEncoder().encode(productMappings) { UserDefaults.standard.set(data, forKey: mappingsStorageKey) }
    }

    func changeQuantity(for item: PantryItem, by amount: Int) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].quantity = max(1, items[index].quantity + amount)
        persist()
    }

    func takeOne(_ item: PantryItem) {
        guard let current = items.first(where: { $0.id == item.id }) else { return }
        if current.quantity <= 1 {
            remove(current)
        } else {
            changeQuantity(for: current, by: -1)
        }
    }

    func remove(_ item: PantryItem) {
        items.removeAll { $0.id == item.id }
        persist()
    }

    func clear() {
        items.removeAll()
        persist()
    }

    func replace(with newItems: [PantryItem]) {
        guard items != newItems else { return }
        items = newItems
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
        scheduleExpiryNotifications()
    }

    private func scheduleExpiryNotifications() {
        let center = UNUserNotificationCenter.current()
        let prefix = "vorrat-expiry-"
        let upcoming = items.filter { $0.expiresAt != nil }
        center.getPendingNotificationRequests { requests in
            center.removePendingNotificationRequests(withIdentifiers: requests.map(\.identifier).filter { $0.hasPrefix(prefix) })
            guard !upcoming.isEmpty else { return }
            center.requestAuthorization(options: [.alert, .sound]) { allowed, _ in
                guard allowed else { return }
                for item in upcoming {
                    guard let expiry = item.expiresAt else { continue }
                    let alertDate = Calendar.current.date(byAdding: .day, value: -1, to: expiry) ?? expiry
                    guard alertDate > Date() else { continue }
                    var components = Calendar.current.dateComponents([.year, .month, .day], from: alertDate)
                    components.hour = 9
                    components.minute = 0
                    let content = UNMutableNotificationContent()
                    content.title = "Bald haltbar?"
                    content.body = "\(item.name) ist am \(expiry.formatted(date: .abbreviated, time: .omitted) ) haltbar."
                    content.sound = .default
                    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                    center.add(UNNotificationRequest(identifier: prefix + item.id.uuidString, content: content, trigger: trigger))
                }
            }
        }
    }
}
