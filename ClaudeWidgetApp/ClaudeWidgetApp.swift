import SwiftUI

@main
struct ClaudeWidgetApp: App {
    @StateObject private var viewModel = UsageViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: 500, height: 400)

        Settings {
            SettingsView()
                .environmentObject(viewModel)
        }
    }
}
