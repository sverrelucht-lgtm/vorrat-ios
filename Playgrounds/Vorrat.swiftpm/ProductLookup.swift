import Foundation

struct ProductDetails {
    let name: String
    let brand: String
    let category: String
}

enum ProductLookupError: LocalizedError {
    case notFound
    case invalidResponse
    case invalidBarcode

    var errorDescription: String? {
        switch self {
        case .notFound: return "Das Produkt wurde nicht in der Datenbank gefunden."
        case .invalidResponse: return "Die Produktdaten konnten gerade nicht geladen werden."
        case .invalidBarcode: return "Der Barcode muss aus 8 bis 14 Ziffern bestehen."
        }
    }
}

enum ProductLookup {
    static func fetch(barcode: String) async throws -> ProductDetails {
        let code = barcode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (8...14).contains(code.count), code.allSatisfy(\.isNumber) else {
            throw ProductLookupError.invalidBarcode
        }
        var components = URLComponents(string: "https://world.openfoodfacts.org/api/v2/product/\(code).json")!
        components.queryItems = [URLQueryItem(name: "fields", value: "product_name,product_name_de,brands,categories_tags")]
        var request = URLRequest(url: components.url!)
        request.setValue("Vorrat-iOS/1.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 12
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let decoded = try? JSONDecoder().decode(Response.self, from: data) else {
            throw ProductLookupError.invalidResponse
        }
        guard decoded.status == 1, let product = decoded.product else { throw ProductLookupError.notFound }
        let name = product.nameGerman?.trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackName = product.name?.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = [name, fallbackName].compactMap { $0 }.first { !$0.isEmpty } ?? ""
        return ProductDetails(name: finalName, brand: product.brands ?? "", category: category(for: product.categories ?? []))
    }

    private static func category(for tags: [String]) -> String {
        let text = tags.joined(separator: " ").lowercased()
        if text.contains("pasta") || text.contains("rice") || text.contains("cereal") || text.contains("grain") { return "Getreide & Pasta" }
        if text.contains("vegetable") || text.contains("fruit") { return "Obst & Gemüse" }
        if text.contains("beverage") || text.contains("drink") || text.contains("water") || text.contains("juice") { return "Getränke" }
        if text.contains("dairy") || text.contains("milk") || text.contains("cheese") || text.contains("yogurt") { return "Milchprodukte" }
        if text.contains("canned") || text.contains("preserv") { return "Konserven" }
        if text.contains("snack") || text.contains("biscuit") || text.contains("chocolate") { return "Snacks" }
        if text.contains("baking") || text.contains("flour") { return "Backen" }
        if text.contains("spice") || text.contains("herb") { return "Gewürze" }
        return "Sonstiges"
    }

    private struct Response: Decodable {
        let status: Int
        let product: Product?
    }
    private struct Product: Decodable {
        let name: String?
        let nameGerman: String?
        let brands: String?
        let categories: [String]?
        enum CodingKeys: String, CodingKey {
            case name = "product_name"
            case nameGerman = "product_name_de"
            case brands
            case categories = "categories_tags"
        }
    }
}
