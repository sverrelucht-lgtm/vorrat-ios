import Foundation
import Combine

struct PantryItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var name: String
    var barcode: String
    var category: String
    var quantity: Int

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
    private let storageKey = "vorrat.pantry.v1"

    init() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([PantryItem].self, from: data) else { return }
        items = saved
    }

    var totalQuantity: Int { items.reduce(0) { $0 + $1.quantity } }

    func item(for barcode: String) -> PantryItem? {
        items.first { !$0.barcode.isEmpty && $0.barcode == barcode }
    }

    func add(name: String, barcode: String, category: String, quantity: Int) {
        if let index = items.firstIndex(where: { !$0.barcode.isEmpty && $0.barcode == barcode }) {
            items[index].quantity += quantity
        } else {
            items.insert(PantryItem(name: name, barcode: barcode, category: category, quantity: quantity), at: 0)
        }
        persist()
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
        items = newItems
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}
