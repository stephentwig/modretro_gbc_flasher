import SwiftUI

@main
struct ChromaticFlasherApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .frame(minWidth: 760, minHeight: 650)
        }
        .windowStyle(.hiddenTitleBar)
    }
}
