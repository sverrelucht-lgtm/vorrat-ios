import SwiftUI
import UIKit

private enum PantryPalette {
    static let paper = Color(red: 0.96, green: 0.96, blue: 0.93)
    static let green = Color(red: 0.19, green: 0.35, blue: 0.26)
    static let ink = Color(red: 0.12, green: 0.21, blue: 0.17)
    static let orange = Color(red: 0.91, green: 0.46, blue: 0.26)
    static let muted = Color(red: 0.45, green: 0.49, blue: 0.43)
}

struct ContentView: View {
    @EnvironmentObject private var pantry: PantryStore
    @StateObject private var cloud = PantryCloudSync()
    @State private var scannerPresented = false
    @State private var cloudSettingsPresented = false
    @State private var entryBarcode: BarcodeEntry?
    @State private var editingItem: PantryItem?
    @State private var notice: String?
    @State private var showClearConfirmation = false
    @State private var displayModePresented = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    hero
                    pantrySection
                    privacyNote
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 34)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(PantryPalette.paper.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) { topBar }
            .sheet(isPresented: $scannerPresented) { scannerSheet }
            .sheet(item: $entryBarcode) { entry in ProductEntrySheet(barcode: entry.code, alreadyInPantry: pantry.item(for: entry.code)) }
            .sheet(item: $editingItem) { item in ProductEntrySheet(barcode: item.barcode, alreadyInPantry: item, editingItem: item) }
            .sheet(isPresented: $cloudSettingsPresented) { PantryCloudSettingsSheet(cloud: cloud) }
            .fullScreenCover(isPresented: $displayModePresented) { PantryDisplayMode() }
            .alert("Speisekammer leeren?", isPresented: $showClearConfirmation) {
                Button("Abbrechen", role: .cancel) { }
                Button("Alles entfernen", role: .destructive) { pantry.clear() }
            } message: { Text("Alle gespeicherten Produkte werden von diesem Gerät entfernt.") }
            .alert("Hinweis", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
                Button("Barcode eintippen") { entryBarcode = BarcodeEntry(code: "") }
                Button("Schließen", role: .cancel) { }
            } message: { Text(notice ?? "") }
            .task {
                await cloud.syncOnLaunch(pantry: pantry)
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(30))
                    guard !Task.isCancelled else { break }
                    await cloud.syncOnLaunch(pantry: pantry)
                }
            }
            .onChange(of: pantry.items) { _, updatedItems in
                guard cloud.isConnected else { return }
                Task { try? await cloud.upload(updatedItems) }
            }
            .onChange(of: pantry.productMappings) { _, mappings in
                guard cloud.isConnected else { return }
                Task { try? await cloud.uploadMappings(mappings) }
            }
        }
        .tint(PantryPalette.green)
    }

    private var topBar: some View {
        HStack {
            HStack(spacing: 9) {
                Text("v.").font(.system(size: 20, weight: .bold, design: .serif)).foregroundStyle(PantryPalette.paper)
                    .frame(width: 34, height: 34).background(PantryPalette.green, in: RoundedRectangle(cornerRadius: 11))
                Text("vorrat").font(.system(size: 20, weight: .bold, design: .rounded)).tracking(-0.7).foregroundStyle(PantryPalette.ink)
                Text(".").foregroundStyle(PantryPalette.orange).font(.system(size: 20, weight: .bold))
            }
            Spacer()
            Button { cloudSettingsPresented = true } label: {
                Image(systemName: cloud.isConnected ? "icloud.fill" : "icloud")
                    .font(.system(size: 15, weight: .medium)).foregroundStyle(cloud.isConnected ? PantryPalette.green : PantryPalette.muted)
                    .frame(width: 32, height: 32).background(.white.opacity(0.72), in: Circle())
            }
            .accessibilityLabel("Cloud-Synchronisierung")
            .keyboardShortcut(",", modifiers: .command)
            Label(cloud.isConnected ? "Synchronisiert" : "Nur auf diesem Gerät", systemImage: cloud.isConnected ? "checkmark.icloud.fill" : "lock.fill")
                .font(.system(size: 10, weight: .medium)).foregroundStyle(PantryPalette.muted)
        }
        .padding(.horizontal, 22).padding(.vertical, 12)
        .background(PantryPalette.paper.opacity(0.97))
        .overlay(alignment: .bottom) { Rectangle().fill(PantryPalette.green.opacity(0.1)).frame(height: 1) }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 17) {
            eyebrow("DEIN KÜCHENÜBERBLICK")
            (Text("Was ist noch\nim ") + Text("Vorrat?").italic().foregroundColor(PantryPalette.orange))
                .font(.system(size: 48, weight: .semibold, design: .serif)).tracking(-2.1).lineSpacing(-2).fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(PantryPalette.ink)
            Text("Einmal scannen, den Überblick behalten.\nDeine Speisekammer – ganz ohne Zettel.")
                .font(.system(size: 13)).lineSpacing(5).foregroundStyle(PantryPalette.muted)
            Button { scannerPresented = true } label: {
                Label("Barcode scannen", systemImage: "barcode.viewfinder")
                    .font(.system(size: 13, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 15)
            }
            .buttonStyle(.borderedProminent).tint(PantryPalette.green).clipShape(RoundedRectangle(cornerRadius: 6))
            .keyboardShortcut("s", modifiers: .command)
            Button { entryBarcode = BarcodeEntry(code: "") } label: {
                HStack { Text("Code eingeben"); Image(systemName: "arrow.right"); Spacer() }
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(PantryPalette.green)
            }
            .keyboardShortcut("n", modifiers: .command)
            .padding(.top, -8)
            Button { displayModePresented = true } label: {
                Label("Speisekammer-Display öffnen", systemImage: "ipad.landscape")
                    .font(.system(size: 12, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 12)
            }
            .buttonStyle(.bordered).tint(PantryPalette.green)
            .keyboardShortcut("d", modifiers: .command)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.58), in: RoundedRectangle(cornerRadius: 12))
        .overlay(alignment: .trailing) { Image(systemName: "leaf.fill").font(.system(size: 64)).rotationEffect(.degrees(-26)).foregroundStyle(Color(red: 0.83, green: 0.86, blue: 0.77)).offset(x: 9, y: -68).clipped() }
    }

    private var pantrySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 9) {
                    eyebrow("GUT ZU WISSEN")
                    Text("In deiner Speisekammer.").font(.system(size: 24, weight: .semibold, design: .serif)).tracking(-0.5).foregroundStyle(PantryPalette.ink)
                }
                Spacer(minLength: 3)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(pantry.totalQuantity)").font(.system(size: 26, weight: .semibold, design: .serif)).foregroundStyle(PantryPalette.ink)
                    Text("PRODUKTE").font(.system(size: 8, weight: .medium)).tracking(1).foregroundStyle(PantryPalette.muted)
                }
            }
            if pantry.items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "sparkle").font(.system(size: 24)).foregroundStyle(PantryPalette.muted)
                    Text("Hier ist noch Platz für deinen Vorrat.").font(.system(size: 12, weight: .semibold)).foregroundStyle(PantryPalette.ink)
                    Text("Scanne dein erstes Produkt und leg los.").font(.system(size: 10)).foregroundStyle(PantryPalette.muted)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 25)
                .background(Color.white.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(PantryPalette.green.opacity(0.19), style: StrokeStyle(lineWidth: 1, dash: [4])))
            } else {
                VStack(spacing: 8) {
                    ForEach(pantry.items) { item in PantryItemRow(item: item) { editingItem = item } }
                }
                Button("Speisekammer leeren", role: .destructive) { showClearConfirmation = true }
                    .font(.system(size: 11, weight: .medium)).padding(.top, 3)
            }
            BackupButtons()
            HStack(spacing: 7) {
                Circle().fill(Color(red: 0.48, green: 0.64, blue: 0.42)).frame(width: 6, height: 6)
                Text("Alles an einem Ort.").font(.system(size: 10)).foregroundStyle(PantryPalette.muted)
            }
            .padding(.top, 12).frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .top) { Rectangle().fill(PantryPalette.green.opacity(0.12)).frame(height: 1) }
        }
    }

    private var privacyNote: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock.shield").foregroundStyle(PantryPalette.green)
            Text(cloud.isConnected
                 ? "Deine Vorratsliste wird über HTTPS mit deinem Server synchronisiert. Für Produktnamen wird der Barcode an Open Food Facts übermittelt."
                 : "Deine Vorratsliste bleibt auf diesem Gerät. Für Produktnamen wird der Barcode an Open Food Facts übermittelt.")
                .font(.system(size: 10)).lineSpacing(3).foregroundStyle(PantryPalette.muted)
        }
    }

    private var scannerSheet: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                BarcodeScannerView(onScan: { code in
                    scannerPresented = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { entryBarcode = BarcodeEntry(code: code) }
                }, onError: { message in notice = message })
                VStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.9), lineWidth: 2)
                        .frame(height: 100).padding(.horizontal, 35)
                        .overlay(alignment: .center) { Rectangle().fill(PantryPalette.orange).frame(height: 2).padding(.horizontal, 42) }
                    Text("Barcode im Rahmen platzieren").font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8).background(.black.opacity(0.52), in: Capsule())
                }
                .padding(.bottom, 50)
                .allowsHitTesting(false)
            }
            .ignoresSafeArea()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Schließen") { scannerPresented = false }.tint(.white).keyboardShortcut(.cancelAction) }
                ToolbarItem(placement: .principal) { Text("Barcode scannen").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white) }
            }
            .toolbarBackground(.black.opacity(0.7), for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .preferredColorScheme(.dark)
        }
        .presentationDragIndicator(.visible)
    }

    private func eyebrow(_ text: String) -> some View {
        HStack(spacing: 7) {
            Rectangle().fill(PantryPalette.orange).frame(width: 20, height: 1)
            Text(text).font(.system(size: 8, weight: .bold)).tracking(1.45).foregroundStyle(PantryPalette.muted)
        }
    }
}

private struct PantryDisplayMode: View {
    @EnvironmentObject private var pantry: PantryStore
    @Environment(\.dismiss) private var dismiss
    @State private var entryBarcode: BarcodeEntry?
    @State private var scannerID = UUID()
    @State private var previousIdleTimerSetting = false
    @State private var scannerError: String?

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()
            BarcodeScannerView(onScan: { code in
                entryBarcode = BarcodeEntry(code: code)
            }, onError: { scannerError = $0 })
            .id(scannerID)
            .ignoresSafeArea()

            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("SPEISEKAMMER").font(.system(size: 11, weight: .bold)).tracking(2)
                        Text("\(pantry.totalQuantity) Stück im Vorrat")
                            .font(.system(size: 15, weight: .medium))
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 14, weight: .bold))
                            .frame(width: 42, height: 42).background(.white.opacity(0.2), in: Circle())
                    }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel("Display-Modus schließen")
                }
                RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.9), lineWidth: 2)
                    .frame(height: 100)
                    .overlay { Rectangle().fill(PantryPalette.orange).frame(height: 2).padding(.horizontal, 8) }
                Text("Barcode zum Hinzufügen oder Entnehmen scannen")
                    .font(.system(size: 14, weight: .medium)).multilineTextAlignment(.center)
                Button { entryBarcode = BarcodeEntry(code: "") } label: {
                    Label("Barcode manuell eingeben", systemImage: "keyboard")
                        .font(.system(size: 13, weight: .semibold))
                }
            }
            .foregroundStyle(.white)
            .padding(22)
            .background(.black.opacity(0.68))
        }
        .statusBarHidden()
        .sheet(item: $entryBarcode, onDismiss: { scannerID = UUID() }) { entry in
            ProductEntrySheet(barcode: entry.code, alreadyInPantry: pantry.item(for: entry.code), displayMode: true)
                .environmentObject(pantry)
        }
        .alert("Kamera nicht verfügbar", isPresented: Binding(get: { scannerError != nil }, set: { if !$0 { scannerError = nil } })) {
            Button("Schließen", role: .cancel) { scannerError = nil }
        } message: { Text(scannerError ?? "") }
        .onAppear {
            previousIdleTimerSetting = UIApplication.shared.isIdleTimerDisabled
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = previousIdleTimerSetting }
    }
}

private struct PantryItemRow: View {
    @EnvironmentObject private var pantry: PantryStore
    let item: PantryItem
    var onEdit: () -> Void

    private var detailLine: String {
        var parts: [String] = [item.location, item.category]
        if !item.barcode.isEmpty {
            parts.append(item.barcode)
        }
        if item.minimumQuantity > 0 {
            parts.append("Minimum \(item.minimumQuantity)")
        }
        if item.packageAmount > 0 {
            let amount: String = item.packageAmount.formatted()
            parts.append("\(amount) \(item.packageUnit)/Packung")
        }
        if let expires = item.expiresAt {
            let date: String = expires.formatted(date: .numeric, time: .omitted)
            parts.append("MHD " + date)
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.symbol).font(.system(size: 16)).foregroundStyle(PantryPalette.green)
                .frame(width: 40, height: 40).background(PantryPalette.paper, in: RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.system(size: 12, weight: .semibold)).lineLimit(1).foregroundStyle(PantryPalette.ink)
                Text(detailLine)
                    .font(.system(size: 9)).lineLimit(1).foregroundStyle(PantryPalette.muted)
                Text("Geändert: " + item.updatedAt.formatted(date: .numeric, time: .shortened))
                    .font(.system(size: 8)).foregroundStyle(PantryPalette.muted.opacity(0.8))
            }
            Spacer(minLength: 4)
            Button { pantry.changeQuantity(for: item, by: -1) } label: { Image(systemName: "minus").font(.system(size: 9, weight: .bold)) }
                .accessibilityLabel("Menge verringern")
            Text("\(item.quantity)").font(.system(size: 11, weight: .semibold).monospacedDigit()).frame(minWidth: 16)
            Button { pantry.changeQuantity(for: item, by: 1) } label: { Image(systemName: "plus").font(.system(size: 9, weight: .bold)) }
                .accessibilityLabel("Menge erhöhen")
            Button(action: onEdit) { Image(systemName: "pencil").font(.system(size: 11)) }
                .accessibilityLabel("\(item.name) bearbeiten")
            Button(role: .destructive) { pantry.remove(item) } label: { Image(systemName: "trash").font(.system(size: 12)) }
                .accessibilityLabel("\(item.name) entfernen")
                .padding(.leading, 4)
        }
        .buttonStyle(.plain)
        .foregroundStyle(PantryPalette.green)
        .padding(11).background(.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(PantryPalette.green.opacity(0.08), lineWidth: 1))
    }
}

private struct ProductEntrySheet: View {
    @EnvironmentObject private var pantry: PantryStore
    @Environment(\.dismiss) private var dismiss
    let barcode: String
    let alreadyInPantry: PantryItem?
    var editingItem: PantryItem? = nil
    var displayMode = false
    private let categories = ["Sonstiges", "Obst & Gemüse", "Getreide & Pasta", "Konserven", "Milchprodukte", "Getränke", "Snacks", "Backen", "Gewürze"]
    @State private var name = ""
    @State private var category = "Sonstiges"
    @State private var quantity = 1
    @State private var isLoading = false
    @State private var message: String?
    @State private var brand = ""
    @State private var tracksMinimum = false
    @State private var minimumQuantity = 1
    @State private var autoAddToShoppingList = false
    @State private var restockFromShoppingList = true
    @State private var restockQuantity = 1
    @State private var hasExpiryDate = false
    @State private var expiresAt = Calendar.current.startOfDay(for: Date())
    @State private var packageAmount = 0.0
    @State private var packageUnit = "g"
    @State private var location = "Speisekammer"
    private enum Field: Hashable { case barcode, name, amount, quantity }
    @FocusState private var focusedField: Field?
    @State private var typedBarcode = ""
    private let units = ["g", "kg", "ml", "l", "Stück"]
    private let locations = ["Speisekammer", "Kühlschrank", "Gefrierfach", "Sonstiges"]

    private var activeBarcode: String {
        barcode.isEmpty ? typedBarcode.trimmingCharacters(in: .whitespacesAndNewlines) : barcode
    }

    private var barcodeField: some View {
        TextField("Barcode eintippen (optional)", text: $typedBarcode)
            .keyboardType(.numberPad)
            .focused($focusedField, equals: .barcode)
            .submitLabel(.search)
            .onSubmit {
                Task { await lookup() }
                focusedField = .name
            }
    }

    private var quantityRow: some View {
        let lowest = tracksMinimum ? 0 : 1
        return HStack {
            Stepper("Menge", value: $quantity, in: lowest...99)
            TextField("Menge", value: $quantity, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 60)
                .focused($focusedField, equals: .quantity)
                .onChange(of: quantity) { _, value in
                    quantity = min(max(value, lowest), 99)
                }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if !barcode.isEmpty {
                        LabeledContent("Barcode", value: barcode)
                            .font(.system(size: 13, design: .monospaced))
                    } else {
                        barcodeField
                    }
                    if let alreadyInPantry {
                        Label("Das hast du schon in deiner Speisekammer (\(alreadyInPantry.quantity) Stück).", systemImage: "checkmark.circle.fill")
                            .font(.system(size: 12, weight: .medium)).foregroundStyle(PantryPalette.green)
                    }
                    if !brand.isEmpty { Text(brand).font(.footnote).foregroundStyle(.secondary) }
                    if let message { Text(message).font(.footnote).foregroundStyle(PantryPalette.green) }
                } header: { Text("Produkt") }

                Section("Dein Vorrat") {
                    TextField("Produktname", text: $name)
                        .textInputAutocapitalization(.sentences)
                        .focused($focusedField, equals: .name)
                        .submitLabel(.done)
                        .onSubmit { focusedField = nil }
                    Picker("Kategorie", selection: $category) {
                        ForEach(categories, id: \.self) { Text($0).tag($0) }
                    }
                    Picker("Lagerort", selection: $location) {
                        ForEach(locations, id: \.self) { Text($0).tag($0) }
                    }
                    HStack {
                        TextField("Inhalt pro Packung", value: $packageAmount, format: .number)
                            .keyboardType(.decimalPad)
                            .focused($focusedField, equals: .amount)
                        Picker("Einheit", selection: $packageUnit) {
                            ForEach(units, id: \.self) { Text($0).tag($0) }
                        }
                        .labelsHidden()
                    }
                    quantityRow
                    Toggle("Mindestbestand überwachen", isOn: $tracksMinimum)
                    if tracksMinimum {
                        Stepper("Mindestbestand: \(minimumQuantity)", value: $minimumQuantity, in: 1...99)
                        Toggle("Bei Unterschreitung auf HA-Einkaufsliste setzen", isOn: $autoAddToShoppingList)
                    }
                    Toggle("Beim Abhaken Bestand auffüllen", isOn: $restockFromShoppingList)
                    if restockFromShoppingList {
                        Stepper("Packungen nach Einkauf: \(restockQuantity)", value: $restockQuantity, in: 1...99)
                    }
                    Toggle("Haltbarkeitsdatum eintragen", isOn: $hasExpiryDate)
                    if hasExpiryDate {
                        DatePicker("Mindestens haltbar bis", selection: $expiresAt, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                    }
                }

                Section {
                    if displayMode, let alreadyInPantry {
                        Button { save() } label: {
                            Label("Hinzufügen (+\(quantity))", systemImage: "plus.circle.fill")
                                .frame(maxWidth: .infinity).fontWeight(.semibold)
                        }
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(isLoading)
                        Button(role: .destructive) { pantry.takeOne(alreadyInPantry); dismiss() } label: {
                            Label("Ein Stück entnehmen", systemImage: "minus.circle")
                                .frame(maxWidth: .infinity).fontWeight(.semibold)
                        }
                        .disabled(isLoading)
                    } else {
                        Button { save() } label: {
                            HStack { Spacer(); Text(editingItem == nil ? "Zur Speisekammer hinzufügen" : "Änderungen speichern").fontWeight(.semibold); Spacer() }
                        }
                        .keyboardShortcut(.return, modifiers: .command)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(editingItem != nil ? "Produkt bearbeiten" : (displayMode ? "Vorrat aktualisieren" : "Produkt hinzufügen"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fertig") { dismiss() }.keyboardShortcut(.cancelAction) }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { focusedField = nil }
                }
            }
            .overlay { if isLoading { ProgressView("Produkt wird gesucht …").padding(20).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)) } }
            .task(id: barcode) { await lookup() }
            .onAppear {
                if barcode.isEmpty && editingItem == nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { focusedField = .barcode }
                }
            }
            .onChange(of: tracksMinimum) { _, enabled in
                if !enabled { quantity = max(1, quantity); autoAddToShoppingList = false }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func lookup() async {
        if let existing = editingItem ?? pantry.item(for: activeBarcode) {
            name = existing.name
            quantity = existing.quantity
            category = existing.category
            location = existing.location
            packageAmount = existing.packageAmount
            packageUnit = existing.packageUnit
            tracksMinimum = existing.minimumQuantity > 0
            minimumQuantity = max(existing.minimumQuantity, 1)
            autoAddToShoppingList = existing.autoAddToShoppingList
            restockFromShoppingList = existing.restockFromShoppingList
            restockQuantity = existing.restockQuantity
            if let date = existing.expiresAt { hasExpiryDate = true; expiresAt = date }
        }
        if let mapping = pantry.mapping(for: activeBarcode) {
            name = mapping.name
            category = mapping.category
            message = "Deine gespeicherte Barcode-Zuordnung wurde verwendet."
            return
        }
        guard !activeBarcode.isEmpty else { message = editingItem == nil ? "Trage den Namen ein, um das Produkt zu speichern." : "Bearbeite die Angaben zu diesem Produkt."; return }
        isLoading = true
        defer { isLoading = false }
        do {
            let product = try await ProductLookup.fetch(barcode: activeBarcode)
            if !product.name.isEmpty { name = product.name }
            brand = product.brand
            category = product.category
            message = "Produkt gefunden. Prüfe den Namen und füge es hinzu."
        } catch {
            message = "\(error.localizedDescription) Du kannst Name und Kategorie selbst eintragen."
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if let editingItem {
            pantry.update(editingItem, name: trimmed, category: category, quantity: quantity, minimumQuantity: tracksMinimum ? minimumQuantity : 0, autoAddToShoppingList: tracksMinimum && autoAddToShoppingList, restockFromShoppingList: restockFromShoppingList, restockQuantity: restockQuantity, expiresAt: hasExpiryDate ? expiresAt : nil, packageAmount: packageAmount, packageUnit: packageUnit, location: location)
        } else {
            pantry.add(name: trimmed, barcode: activeBarcode, category: category, quantity: quantity, minimumQuantity: tracksMinimum ? minimumQuantity : 0, autoAddToShoppingList: tracksMinimum && autoAddToShoppingList, restockFromShoppingList: restockFromShoppingList, restockQuantity: restockQuantity, expiresAt: hasExpiryDate ? expiresAt : nil, packageAmount: packageAmount, packageUnit: packageUnit, location: location)
        }
        pantry.rememberMapping(barcode: activeBarcode, name: trimmed, category: category)
        dismiss()
    }
}

private struct PantryCloudSettingsSheet: View {
    @EnvironmentObject private var pantry: PantryStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var cloud: PantryCloudSync
    @State private var serverURL = ""
    @State private var accessToken = ""
    @State private var isWorking = false
    private enum Field: Hashable { case server, token }
    @FocusState private var focusedField: Field?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("https://dein-server.ts.net", text: $serverURL)
                        .textInputAutocapitalization(.never).keyboardType(.URL).autocorrectionDisabled()
                        .focused($focusedField, equals: .server)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .token }
                    SecureField(cloud.isConfigured ? "Gespeicherter Schlüssel · leer lassen" : "Zugriffsschlüssel", text: $accessToken)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .focused($focusedField, equals: .token)
                        .submitLabel(.done)
                        .onSubmit { focusedField = nil }
                } header: { Text("Dein Server") } footer: {
                    Text("Deine Speisekammer wird über HTTPS synchronisiert. Der Zugriffsschlüssel wird sicher im Schlüsselbund gespeichert.")
                }

                Section {
                    if isWorking { HStack { ProgressView(); Text("Verbinde …").font(.footnote) } }
                    else { Text(cloud.status).font(.footnote).foregroundStyle(cloud.isConnected ? PantryPalette.green : PantryPalette.muted) }
                    Button { Task { await connect() } } label: {
                        HStack { Spacer(); Text(cloud.isConfigured ? "Verbinden und synchronisieren" : "Cloud verbinden").fontWeight(.semibold); Spacer() }
                    }
                    .disabled(isWorking || serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if cloud.isConfigured {
                    Section {
                        Button("Cloud-Verbindung trennen", role: .destructive) {
                            cloud.disconnect()
                            accessToken = ""
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Cloud-Synchronisierung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fertig") { dismiss() }.keyboardShortcut(.cancelAction) }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fertig") { focusedField = nil }
                }
            }
            .onAppear { serverURL = cloud.serverURL }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    @MainActor
    private func connect() async {
        isWorking = true
        let connected = await cloud.connect(url: serverURL, accessToken: accessToken, pantry: pantry)
        isWorking = false
        if connected { accessToken = ""; dismiss() }
    }
}

private struct BarcodeEntry: Identifiable {
    let id = UUID()
    let code: String
}
