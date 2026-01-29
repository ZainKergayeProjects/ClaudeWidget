import SwiftUI

struct ContentView: View {
    @EnvironmentObject var viewModel: UsageViewModel
    @State private var showingSettings = false

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isConfigured {
                    UsageDashboardView()
                } else {
                    OnboardingView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    HStack {
                        if viewModel.isLoading {
                            ProgressView()
                                .scaleEffect(0.7)
                        }

                        Button {
                            Task {
                                await viewModel.refreshUsage()
                            }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .disabled(viewModel.isLoading || !viewModel.isConfigured)
                        .keyboardShortcut("r", modifiers: .command)

                        Button {
                            showingSettings = true
                        } label: {
                            Image(systemName: "gear")
                        }
                        .keyboardShortcut(",", modifiers: .command)
                    }
                }
            }
        }
        .frame(minWidth: 450, minHeight: 350)
        .sheet(isPresented: $showingSettings) {
            SettingsView()
                .frame(width: 450, height: 500)
        }
        .alert("Error", isPresented: .init(
            get: { viewModel.error != nil },
            set: { if !$0 { viewModel.error = nil } }
        )) {
            Button("OK") { viewModel.error = nil }
        } message: {
            Text(viewModel.error ?? "")
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(UsageViewModel())
}
