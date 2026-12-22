import SwiftUI

@main
struct PhyxCalcNeoMobileApp: App {
    @StateObject private var store = PhyxCalcNeoMobileApp.makeStore()
    @Environment(\.scenePhase) private var scenePhase

    @MainActor private static func makeStore() -> NeoStore {
        guard CommandLine.arguments.contains("--neo-ui-testing") else { return NeoStore() }
        let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PhyxCalcNeoUITests", isDirectory: true)
        if CommandLine.arguments.contains("--neo-ui-reset") {
            try? FileManager.default.removeItem(at: directory)
        }
        return NeoStore(directory: directory)
    }

    var body: some Scene {
        WindowGroup {
            NeoMainView(store: store)
                .environment(\.locale, Locale(identifier: store.settings.language))
                .task {
                    #if canImport(UIKit)
                    if CommandLine.arguments.contains("--neo-ui-check") { await NeoMobileUICheck.run(store) }
                    #endif
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { store.saveNow() }
        }
    }
}
