import SwiftUI

@main
struct VorratApp: App {
    @StateObject private var pantry = PantryStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(pantry)
                .preferredColorScheme(.light)
        }
    }
}
