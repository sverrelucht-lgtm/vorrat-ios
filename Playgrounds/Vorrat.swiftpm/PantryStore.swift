import Foundation
import Combine
import UserNotifications

struct ProductMapping: Codable, Equatable {
    var name: String
    var category: String
}

private extension Date {
    /// Datumswerte werden als Unix-Sekunden (seit 1970) gespeichert und an den Server gesendet.
    /// Frühere App-Versionen haben durch den Swift-Standard Sekunden seit 2001 geschrieben.
    /// Solche Werte sind kleiner als 978307200 (= 1.1.2001 in Unix-Zeit) und werden hier
    /// als Referenzdatum gelesen, damit bereits gespeicherte Daten korrekt bleiben.
    init(storedSeconds seconds: Double) {
        let unix = seconds > 1e12 ? seconds / 1000 : seconds
        if unix <= 0 {
            self = .distantPast
        } else if unix < 978_307_200 {
            self = Date(timeIntervalSinceReferenceDate: unix)
        } else {
            self = Date(timeIntervalSince1970: unix)
        }
    }
}

struct PantryItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var barcode: String
    var category: String
    var quantity: Int
    var minimumQuantity: Int
    var autoAddToShoppingList: Bool
    var restockFromShoppingList: Bool
    var restockQuantity: Int
    var expiresAt: Date?
    var packageAmount: Double
    var packageUnit: String
    var location: String
    var updatedAt: Date

    init(id: UUID = UUID(), name: String, barcode: String, category: String, quantity: Int, minimumQuantity: Int = 0, autoAddToShoppingList: Bool = false, restockFromShoppingList: Bool = false, restockQuantity: Int = 1, expiresAt: Date? = nil, packageAmount: Double = 0, packageUnit: String = "g", location: String = "Speisekammer", updatedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.barcode = barcode
        self.category = category
        self.quantity = quantity
        self.minimumQuantity = minimumQuantity
        self.autoAddToShoppingList = autoAddToShoppingList
        self.restockFromShoppingList = restockFromShoppingList
        self.restockQuantity = restockQuantity
        self.expiresAt = expiresAt
        self.packageAmount = packageAmount
        self.packageUnit = packageUnit
        self.location = location
        self.updatedAt = updatedAt
    }

    enum CodingKeys: String, CodingKey { case id, name, barcode, category, quantity, qty, minimumQuantity, autoAddToShoppingList, restockFromShoppingList, restockQuantity, expiresAt, packageAmount, packageUnit, location, updatedAt, addedAt }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? values.decode(UUID.self, forKey: .id)) ?? UUID()
        name = try values.decode(String.self, forKey: .name)
        barcode = (try? values.decode(String.self, forKey: .barcode)) ?? ""
        category = (try? values.decode(String.self, forKey: .category)) ?? "Sonstiges"
        quantity = (try? values.decode(Int.self, forKey: .quantity)) ?? (try? values.decode(Int.self, forKey: .qty)) ?? 1
        minimumQuantity = (try? values.decode(Int.self, forKey: .minimumQuantity)) ?? 0
        autoAddToShoppingList = (try? values.decode(Bool.self, forKey: .autoAddToShoppingList)) ?? false
        restockFromShoppingList = (try? values.decode(Bool.self, forKey: .restockFromShoppingList)) ?? false
        restockQuantity = (try? values.decode(Int.self, forKey: .restockQuantity)) ?? 1
        if let seconds = try? values.decode(Double.self, forKey: .expiresAt) { expiresAt = Date(storedSeconds: seconds) }
        else { expiresAt = nil }
        packageAmount = (try? values.decode(Double.self, forKey: .packageAmount)) ?? 0
        packageUnit = (try? values.decode(String.self, forKey: .packageUnit)) ?? "g"
        location = (try? values.decode(String.self, forKey: .location)) ?? "Speisekammer"
        if let seconds = try? values.decode(Double.self, forKey: .updatedAt) { updatedAt = Date(storedSeconds: seconds) }
        else if let seconds = try? values.decode(Double.self, forKey: .addedAt) { updatedAt = Date(storedSeconds: seconds) }
        else { updatedAt = .distantPast }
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
        try values.encode(restockFromShoppingList, forKey: .restockFromShoppingList)
        try values.encode(restockQuantity, forKey: .restockQuantity)
        try values.encodeIfPresent(expiresAt?.timeIntervalSince1970, forKey: .expiresAt)
        try values.encode(packageAmount, forKey: .packageAmount)
        try values.encode(packageUnit, forKey: .packageUnit)
        try values.encode(location, forKey: .location)
        try values.encode(updatedAt.timeIntervalSince1970, forKey: .updatedAt)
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

/// Speichert Daten zusätzlich als Datei im Documents-Ordner der App.
/// Das ist robuster als UserDefaults, wenn die App z. B. aus Swift Playgrounds heraus beendet wird.
private enum DiskStorage {
    static func url(_ name: String) -> URL? {
        guard let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        let folder = base.appendingPathComponent("Vorrat", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(name)
    }

    static func read(_ name: String) -> Data? {
        guard let url = url(name) else { return nil }
        return try? Data(contentsOf: url)
    }

    static func write(_ data: Data, to name: String) {
        guard let url = url(name) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

@MainActor
final class PantryStore: ObservableObject {
    @Published private(set) var items: [PantryItem] = []
    @Published private(set) var productMappings: [String: ProductMapping] = [:]
    private let storageKey = "vorrat.pantry.v1"
    private let mappingsStorageKey = "vorrat.product-mappings.v1"

    private let itemsFile = "pantry.json"
    private let mappingsFile = "mappings.json"

    init() {
        let itemData = DiskStorage.read(itemsFile) ?? UserDefaults.standard.data(forKey: storageKey)
        if let itemData, let saved = try? JSONDecoder().decode([PantryItem].self, from: itemData) { items = saved }
        let mappingData = DiskStorage.read(mappingsFile) ?? UserDefaults.standard.data(forKey: mappingsStorageKey)
        if let mappingData, let mappings = try? JSONDecoder().decode([String: ProductMapping].self, from: mappingData) {
            productMappings = mappings
        }
    }

    private func saveMappings() {
        guard let data = try? JSONEncoder().encode(productMappings) else { return }
        DiskStorage.write(data, to: mappingsFile)
        UserDefaults.standard.set(data, forKey: mappingsStorageKey)
    }

    func backupData() -> Data? {
        try? JSONEncoder().encode(PantryBackup(items: items, mappings: productMappings))
    }

    @discardableResult
    func restoreBackup(_ data: Data) -> Bool {
        guard let backup = try? JSONDecoder().decode(PantryBackup.self, from: data) else { return false }
        items = backup.items
        productMappings = backup.mappings
        persist()
        saveMappings()
        return true
    }

    var totalQuantity: Int { items.reduce(0) { $0 + $1.quantity } }

    func item(for barcode: String) -> PantryItem? {
        items.first { !$0.barcode.isEmpty && $0.barcode == barcode }
    }

    func add(name: String, barcode: String, category: String, quantity: Int, minimumQuantity: Int? = nil, autoAddToShoppingList: Bool? = nil, restockFromShoppingList: Bool? = nil, restockQuantity: Int? = nil, expiresAt: Date? = nil, packageAmount: Double? = nil, packageUnit: String? = nil, location: String? = nil) {
        if let index = items.firstIndex(where: { !$0.barcode.isEmpty && $0.barcode == barcode }) {
            items[index].quantity = min(99, items[index].quantity + quantity)
            if let minimumQuantity { items[index].minimumQuantity = minimumQuantity }
            if let autoAddToShoppingList { items[index].autoAddToShoppingList = autoAddToShoppingList }
            if let restockFromShoppingList { items[index].restockFromShoppingList = restockFromShoppingList }
            if let restockQuantity { items[index].restockQuantity = restockQuantity }
            items[index].expiresAt = expiresAt
            if let packageAmount { items[index].packageAmount = packageAmount }
            if let packageUnit { items[index].packageUnit = packageUnit }
            if let location { items[index].location = location }
            items[index].updatedAt = Date()
        } else {
            items.insert(PantryItem(name: name, barcode: barcode, category: category, quantity: quantity, minimumQuantity: minimumQuantity ?? 0, autoAddToShoppingList: autoAddToShoppingList ?? false, restockFromShoppingList: restockFromShoppingList ?? false, restockQuantity: restockQuantity ?? 1, expiresAt: expiresAt, packageAmount: packageAmount ?? 0, packageUnit: packageUnit ?? "g", location: location ?? "Speisekammer"), at: 0)
        }
        persist()
    }

    func mapping(for barcode: String) -> ProductMapping? { productMappings[barcode] }

    func rememberMapping(barcode: String, name: String, category: String) {
        guard (8...14).contains(barcode.count), barcode.allSatisfy(\.isNumber) else { return }
        productMappings[barcode] = ProductMapping(name: name, category: category)
        saveMappings()
    }

    func replaceMappings(with mappings: [String: ProductMapping]) {
        guard productMappings != mappings else { return }
        productMappings = mappings
        saveMappings()
    }

    func changeQuantity(for item: PantryItem, by amount: Int) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        let floor = items[index].minimumQuantity > 0 ? 0 : 1
        items[index].quantity = max(floor, min(99, items[index].quantity + amount))
        items[index].updatedAt = Date()
        persist()
    }

    func takeOne(_ item: PantryItem) {
        guard let current = items.first(where: { $0.id == item.id }) else { return }
        if current.quantity <= 1 && current.minimumQuantity == 0 {
            remove(current)
        } else {
            changeQuantity(for: current, by: -1)
        }
    }

    func remove(_ item: PantryItem) {
        items.removeAll { $0.id == item.id }
        persist()
    }

    func update(_ item: PantryItem, name: String, category: String, quantity: Int, minimumQuantity: Int, autoAddToShoppingList: Bool, restockFromShoppingList: Bool, restockQuantity: Int, expiresAt: Date?, packageAmount: Double, packageUnit: String, location: String) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].name = name
        items[index].category = category
        items[index].quantity = max(minimumQuantity > 0 ? 0 : 1, min(99, quantity))
        items[index].minimumQuantity = minimumQuantity
        items[index].autoAddToShoppingList = autoAddToShoppingList
        items[index].restockFromShoppingList = restockFromShoppingList
        items[index].restockQuantity = restockQuantity
        items[index].expiresAt = expiresAt
        items[index].packageAmount = packageAmount
        items[index].packageUnit = packageUnit
        items[index].location = location
        items[index].updatedAt = Date()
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
        DiskStorage.write(data, to: itemsFile)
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
