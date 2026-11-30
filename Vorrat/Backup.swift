import SwiftUI
import UniformTypeIdentifiers

/// Inhalt der Sicherungsdatei (JSON).
struct PantryBackup: Codable {
    var items: [PantryItem]
    var mappings: [String: ProductMapping]
}

struct PantryBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        data = contents
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// Zwei Knöpfe zum Sichern und Wiederherstellen der Speisekammer als Datei.
struct BackupButtons: View {
    @EnvironmentObject private var pantry: PantryStore
    @State private var isExporting = false
    @State private var isImporting = false
    @State private var message: String?
    @State private var pendingBackup: Data?

    var body: some View {
        HStack(spacing: 10) {
            Button { isExporting = true } label: {
                Label("Als Datei sichern", systemImage: "square.and.arrow.up")
                    .font(.system(size: 11, weight: .medium))
            }
            Button { isImporting = true } label: {
                Label("Aus Datei laden", systemImage: "square.and.arrow.down")
                    .font(.system(size: 11, weight: .medium))
            }
        }
        .buttonStyle(.bordered)
        .fileExporter(
            isPresented: $isExporting,
            document: PantryBackupDocument(data: pantry.backupData() ?? Data()),
            contentType: .json,
            defaultFilename: "Vorrat-Sicherung"
        ) { result in
            switch result {
            case .success: message = "Sicherung gespeichert."
            case .failure: message = "Die Sicherung konnte nicht gespeichert werden."
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            if let data = try? Data(contentsOf: url),
               (try? JSONDecoder().decode(PantryBackup.self, from: data)) != nil {
                pendingBackup = data
            } else {
                message = "Die Datei konnte nicht gelesen werden."
            }
        }
        .confirmationDialog("Sicherung wiederherstellen?", isPresented: Binding(get: { pendingBackup != nil }, set: { if !$0 { pendingBackup = nil } })) {
            Button("Wiederherstellen", role: .destructive) {
                if let data = pendingBackup, pantry.restoreBackup(data) {
                    message = "Sicherung geladen. Die Speisekammer wurde ersetzt."
                } else {
                    message = "Die Datei konnte nicht gelesen werden."
                }
                pendingBackup = nil
            }
            Button("Abbrechen", role: .cancel) { pendingBackup = nil }
        } message: {
            Text("Der aktuelle Vorrat und die Produktzuordnungen werden durch die Sicherungsdatei ersetzt.")
        }
        .alert("Sicherung", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) { }
        } message: { Text(message ?? "") }
    }
}

