import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var viewModel: UsageViewModel
    @Environment(\.dismiss) var dismiss
    @State private var isSaving = false
    @State private var showingClearConfirmation = false
    @State private var showingHelp = false
    @State private var detectionStatus: DetectionStatus = .notChecked

    enum DetectionStatus {
        case notChecked
        case checking
        case found
        case notFound
    }

    var body: some View {
        ZStack {
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5, 0], [1, 0],
                [0, 0.5], [0.5, 0.5], [1, 0.5],
                [0, 1], [0.5, 1], [1, 1]
            ], colors: [
                .indigo.opacity(0.12), .purple.opacity(0.08), .blue.opacity(0.12),
                .purple.opacity(0.06), .clear, .indigo.opacity(0.06),
                .blue.opacity(0.08), .purple.opacity(0.06), .indigo.opacity(0.1)
            ])
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    HStack(spacing: 12) {
                        Image(systemName: "brain.head.profile")
                            .font(.title)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.purple)
                        VStack(alignment: .leading) {
                            Text("Claude Widget Setup")
                                .font(.title3.bold())
                            Text("Connect to your Claude account")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            showingHelp = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .font(.title2)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)

                    // Quick Setup
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Image(systemName: "wand.and.stars")
                                .foregroundStyle(.purple)
                            Text("Quick Setup")
                                .font(.headline)
                        }

                        Text("Use your Claude Code CLI login, or credentials you saved before.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack {
                            Button {
                                detectExistingCredentials()
                            } label: {
                                HStack(spacing: 6) {
                                    if detectionStatus == .checking {
                                        ProgressView()
                                            .scaleEffect(0.7)
                                    } else {
                                        Image(systemName: "magnifyingglass")
                                    }
                                    Text("Auto-Detect")
                                }
                            }
                            .buttonStyle(.glass)
                            .disabled(detectionStatus == .checking)

                            Spacer()

                            switch detectionStatus {
                            case .found:
                                Label("Found!", systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .font(.caption)
                            case .notFound:
                                Label("Not found", systemImage: "xmark.circle")
                                    .foregroundStyle(.secondary)
                                    .font(.caption)
                            default:
                                EmptyView()
                            }
                        }
                    }
                    .padding(16)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal, 20)

                    // Manual Setup
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Manual Setup")
                            .font(.headline)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Session Key")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            SecureField("sk-ant-sid01-xxxxx...", text: $viewModel.authToken)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                            Text("Get this from claude.ai cookies")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Organization ID")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            TextField("xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx", text: $viewModel.organizationId)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                            Text("Anthropic Console → Settings → Organization")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(16)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal, 20)

                    // General
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle("Open at login", isOn: Binding(
                            get: { viewModel.launchAtLogin },
                            set: { viewModel.setLaunchAtLogin($0) }
                        ))
                        .font(.headline)
                        Text("Keeps the widget's data fresh. Claude Code logins expire within hours.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(16)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal, 20)

                    // Error
                    if let error = viewModel.error {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                            Text(error)
                                .font(.caption)
                        }
                        .padding(12)
                        .glassEffect(.regular.tint(.red.opacity(0.2)), in: RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal, 20)
                    }

                    // Actions
                    HStack {
                        if viewModel.isConfigured {
                            Button(role: .destructive) {
                                showingClearConfirmation = true
                            } label: {
                                Label("Clear All", systemImage: "trash")
                            }
                            .buttonStyle(.glass)
                        }

                        Spacer()

                        Button("Cancel") {
                            dismiss()
                        }
                        .keyboardShortcut(.escape)

                        Button {
                            Task {
                                isSaving = true
                                if await viewModel.saveConfiguration() {
                                    dismiss()
                                }
                                isSaving = false
                            }
                        } label: {
                            HStack(spacing: 6) {
                                if isSaving {
                                    ProgressView()
                                        .scaleEffect(0.7)
                                }
                                Text("Save & Connect")
                            }
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(isSaving || !isFormValid)
                        .keyboardShortcut(.return)
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.vertical)
            }
        }
        .frame(minWidth: 450, minHeight: 420)
        .sheet(isPresented: $showingHelp) {
            HelpSheet()
        }
        .confirmationDialog(
            "Clear All Data?",
            isPresented: $showingClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clear All", role: .destructive) {
                viewModel.clearConfiguration()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will remove all saved credentials and cached data.")
        }
        .onAppear {
            viewModel.authMethod = .sessionKey
        }
    }

    private var isFormValid: Bool {
        !viewModel.authToken.isEmpty &&
        !viewModel.organizationId.isEmpty &&
        viewModel.authToken.hasPrefix("sk-ant-sid")
    }

    private func detectExistingCredentials() {
        detectionStatus = .checking
        Task {
            if await viewModel.connectClaudeCode() {
                detectionStatus = .found
                dismiss()
            } else if viewModel.detectExistingCredentials() {
                detectionStatus = .found
            } else {
                detectionStatus = .notFound
            }
        }
    }
}

// MARK: - Help Sheet

struct HelpSheet: View {
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("How to Get Your Credentials")
                    .font(.title2.bold())
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Session Key", systemImage: "key.fill")
                            .font(.headline)
                        Text("1. Open **claude.ai** in your browser")
                        Text("2. Open Developer Tools (⌘⌥I)")
                        Text("3. Go to **Application** → **Cookies** → **claude.ai**")
                        Text("4. Find the cookie named **sessionKey**")
                        Text("5. Copy the value (starts with `sk-ant-sid01-`)")
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Label("Organization ID", systemImage: "building.2.fill")
                            .font(.headline)
                        Text("1. Go to **console.anthropic.com**")
                        Text("2. Click **Settings** in the sidebar")
                        Text("3. Find and copy your **Organization ID**")
                    }
                }
            }

            Spacer()

            Button("Got It") {
                dismiss()
            }
            .buttonStyle(.glassProminent)
            .frame(maxWidth: .infinity)
        }
        .padding()
        .frame(width: 450, height: 450)
    }
}

#Preview {
    SettingsView()
        .environmentObject(UsageViewModel())
        .frame(width: 500, height: 500)
}
