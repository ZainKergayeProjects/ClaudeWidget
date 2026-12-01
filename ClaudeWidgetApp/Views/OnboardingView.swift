import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject var viewModel: UsageViewModel
    @State private var isShowingSetup = false
    @State private var credentialsDetected = false

    var body: some View {
        ZStack {
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5, 0], [1, 0],
                [0, 0.5], [0.5, 0.5], [1, 0.5],
                [0, 1], [0.5, 1], [1, 1]
            ], colors: [
                .purple.opacity(0.2), .indigo.opacity(0.15), .blue.opacity(0.2),
                .indigo.opacity(0.1), .clear, .purple.opacity(0.1),
                .blue.opacity(0.15), .purple.opacity(0.1), .indigo.opacity(0.18)
            ])
            .ignoresSafeArea()

            VStack(spacing: 32) {
                Spacer()

                Image(systemName: "brain.head.profile")
                    .font(.system(size: 72))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.purple)

                VStack(spacing: 8) {
                    Text("Claude Widget")
                        .font(.largeTitle.bold())
                    Text("Monitor your Claude Code API usage\ndirectly from your desktop.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: 300)
                }

                VStack(spacing: 12) {
                    Button {
                        isShowingSetup = true
                    } label: {
                        Label("Get Started", systemImage: "arrow.right.circle.fill")
                            .frame(maxWidth: 200)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)

                    if credentialsDetected {
                        Label("Existing credentials detected", systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }

                Spacer()

                HStack(spacing: 24) {
                    FeatureItem(icon: "chart.bar.fill", title: "Real-time", description: "Track session & weekly limits")
                    FeatureItem(icon: "bell.badge.fill", title: "Alerts", description: "Know when approaching limits")
                    FeatureItem(icon: "square.grid.2x2.fill", title: "Widget", description: "Desktop widget support")
                }
                .padding(.horizontal)

                Spacer()
            }
            .padding(40)
        }
        .sheet(isPresented: $isShowingSetup) {
            SettingsView()
                .frame(width: 450, height: 500)
        }
        .onAppear {
            DispatchQueue.global(qos: .userInitiated).async {
                let detected = KeychainManager.shared.getOwnCredentials() != nil
                    || KeychainManager.shared.hasClaudeCodeCredentials()
                DispatchQueue.main.async {
                    credentialsDetected = detected
                }
            }
        }
    }
}

struct FeatureItem: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.purple)
            Text(title)
                .font(.caption.bold())
            Text(description)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    OnboardingView()
        .environmentObject(UsageViewModel())
        .frame(width: 500, height: 450)
}
