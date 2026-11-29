import Combine
import Foundation
import Security

@MainActor
final class PantryCloudSync: ObservableObject {
    @Published private(set) var isConnected = false
    @Published var status = "Nur auf diesem iPhone gespeichert"
    @Published private(set) var serverURL = UserDefaults.standard.string(forKey: "vorrat.cloud.url") ?? ""
    private var token: String? = KeychainSecret.read()
    private var syncing = false
    private var uploadInFlight = false
    private var pendingUpload: [PantryItem]?

    var isConfigured: Bool { !serverURL.isEmpty && token != nil }

    func connect(url: String, accessToken: String, pantry: PantryStore) async -> Bool {
        let oldServerURL = serverURL
        let oldToken = token
        do {
            let normalized = try normalizeURL(url)
            let initializedKey = initialSyncKey(for: normalized)
            let hasInitialized = UserDefaults.standard.bool(forKey: initializedKey)
            let effectiveToken = accessToken.isEmpty ? (token ?? "") : accessToken
            guard effectiveToken.count >= 40 else { throw CloudError.message("Der Zugriffsschlüssel ist ungültig.") }
            serverURL = normalized
            token = effectiveToken
            isConnected = false
            status = "Verbinde mit deinem Server …"
            let remote = try await fetch()
            if !remote.isEmpty {
                pantry.replace(with: remote)
            } else if !hasInitialized && !pantry.items.isEmpty {
                try await upload(pantry.items)
            } else if hasInitialized {
                pantry.replace(with: [])
            }
            let catalogKey = initialCatalogKey(for: normalized)
            var catalogSupported = false
            // nil bedeutet: Der Server kennt /api/catalog nicht. Dann bleiben die Zuordnungen lokal.
            if let remoteMappings = try await fetchMappings() {
                catalogSupported = true
                if !remoteMappings.isEmpty {
                    pantry.replaceMappings(with: remoteMappings)
                } else if !UserDefaults.standard.bool(forKey: catalogKey), !pantry.productMappings.isEmpty {
                    try await uploadMappings(pantry.productMappings)
                } else if UserDefaults.standard.bool(forKey: catalogKey) {
                    pantry.replaceMappings(with: [:])
                }
            }
            try KeychainSecret.save(effectiveToken)
            UserDefaults.standard.set(normalized, forKey: "vorrat.cloud.url")
            UserDefaults.standard.set(true, forKey: initializedKey)
            if catalogSupported { UserDefaults.standard.set(true, forKey: catalogKey) }
            isConnected = true
            status = "Mit deinem Server synchronisiert"
            return true
        } catch {
            serverURL = oldServerURL
            token = oldToken
            isConnected = false
            status = error.localizedDescription
            return false
        }
    }

    func syncOnLaunch(pantry: PantryStore) async {
        guard isConfigured else { return }
        syncing = true
        defer { syncing = false }
        do {
            let remote = try await fetch()
            let initializedKey = initialSyncKey(for: serverURL)
            let hasInitialized = UserDefaults.standard.bool(forKey: initializedKey)
            if !hasInitialized && remote.isEmpty && !pantry.items.isEmpty {
                syncing = false
                try await upload(pantry.items)
                syncing = true
            } else {
                pantry.replace(with: remote)
            }
            let catalogKey = initialCatalogKey(for: serverURL)
            // nil bedeutet: Der Server kennt /api/catalog nicht. Dann bleiben die Zuordnungen lokal.
            if let mappings = try await fetchMappings() {
                let hasCatalogInitialized = UserDefaults.standard.bool(forKey: catalogKey)
                if !hasCatalogInitialized && mappings.isEmpty && !pantry.productMappings.isEmpty {
                    syncing = false
                    try await uploadMappings(pantry.productMappings)
                    syncing = true
                } else {
                    pantry.replaceMappings(with: mappings)
                }
                UserDefaults.standard.set(true, forKey: catalogKey)
            }
            isConnected = true
            status = "Mit deinem Server synchronisiert"
            UserDefaults.standard.set(true, forKey: initializedKey)
        } catch {
            isConnected = false
            status = error.localizedDescription
        }
    }

    func upload(_ items: [PantryItem]) async throws {
        guard !syncing, isConfigured else { return }
        if uploadInFlight {
            pendingUpload = items
            return
        }
        uploadInFlight = true
        defer { uploadInFlight = false }
        var nextItems = items
        repeat {
            do {
                var request = try makeRequest(path: "/api/pantry", method: "PUT")
                request.httpBody = try JSONEncoder().encode(nextItems)
                let (_, response) = try await URLSession.shared.data(for: request)
                try check(response)
            } catch {
                pendingUpload = nil
                isConnected = false
                status = error.localizedDescription
                throw error
            }
            guard let queued = pendingUpload else { break }
            nextItems = queued
            pendingUpload = nil
        } while true
        isConnected = true
        status = "Änderungen synchronisiert"
    }

    func uploadMappings(_ mappings: [String: ProductMapping]) async throws {
        guard isConfigured else { return }
        var request = try makeRequest(path: "/api/catalog", method: "PUT")
        request.httpBody = try JSONEncoder().encode(CatalogPayload(products: mappings))
        let (_, response) = try await URLSession.shared.data(for: request)
        if (response as? HTTPURLResponse)?.statusCode == 404 { return } // Server ohne Katalog
        try check(response)
        status = "Änderungen synchronisiert"
    }

    func disconnect() {
        KeychainSecret.delete()
        token = nil
        serverURL = ""
        UserDefaults.standard.removeObject(forKey: "vorrat.cloud.url")
        isConnected = false
        status = "Nur auf diesem iPhone gespeichert"
    }

    private func fetch() async throws -> [PantryItem] {
        let request = try makeRequest(path: "/api/pantry", method: "GET")
        let (data, response) = try await URLSession.shared.data(for: request)
        try check(response)
        return try JSONDecoder().decode(PantryResponse.self, from: data).items
    }

    private func fetchMappings() async throws -> [String: ProductMapping]? {
        let request = try makeRequest(path: "/api/catalog", method: "GET")
        let (data, response) = try await URLSession.shared.data(for: request)
        if (response as? HTTPURLResponse)?.statusCode == 404 { return nil } // Server ohne Katalog
        try check(response)
        return try JSONDecoder().decode(CatalogPayload.self, from: data).products
    }

    private func makeRequest(path: String, method: String) throws -> URLRequest {
        guard let token, let url = URL(string: serverURL + path) else { throw CloudError.message("Server-Adresse oder Zugriffsschlüssel fehlt.") }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 15
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return request
    }

    private func check(_ response: URLResponse) throws {
        guard let response = response as? HTTPURLResponse else { throw CloudError.message("Keine gültige Server-Antwort.") }
        guard response.statusCode == 200 else {
            throw CloudError.message(response.statusCode == 401 ? "Der Zugriffsschlüssel stimmt nicht." : "Server antwortet mit Fehler \(response.statusCode).")
        }
    }

    private func normalizeURL(_ value: String) throws -> String {
        guard let url = URLComponents(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme == "https", let host = url.host, !host.isEmpty else {
            throw CloudError.message("Bitte gib eine HTTPS-Adresse deines Servers ein.")
        }
        return "https://\(host)\(url.port.map { ":\($0)" } ?? "")"
    }

    private func initialSyncKey(for url: String) -> String {
        "vorrat.cloud.initial-sync.\(url)"
    }

    private func initialCatalogKey(for url: String) -> String {
        "vorrat.cloud.initial-catalog-sync.\(url)"
    }

    private struct PantryResponse: Decodable { let items: [PantryItem] }
    private struct CatalogPayload: Codable { let products: [String: ProductMapping] }
    private enum CloudError: LocalizedError {
        case message(String)
        var errorDescription: String? { if case .message(let text) = self { return text }; return nil }
    }
}

private enum KeychainSecret {
    private static let service = "de.codex.vorrat.cloud"
    private static let account = "api-token"

    static func read() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account, kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ value: String) throws {
        let data = Data(value.utf8)
        let key: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
        SecItemDelete(key as CFDictionary)
        var add = key
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        guard SecItemAdd(add as CFDictionary, nil) == errSecSuccess else {
            throw NSError(domain: "Vorrat.Keychain", code: 1, userInfo: [NSLocalizedDescriptionKey: "Der Schlüssel konnte nicht sicher gespeichert werden."])
        }
    }

    static func delete() {
        let key: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
        SecItemDelete(key as CFDictionary)
    }
}
