import SwiftUI

struct UsageDashboardView: View {
    @EnvironmentObject var viewModel: UsageViewModel

    var body: some View {
        ZStack {
            // Ambient background gradient
            MeshGradient(width: 3, height: 3, points: [
                [0, 0], [0.5, 0], [1, 0],
                [0, 0.5], [0.5, 0.5], [1, 0.5],
                [0, 1], [0.5, 1], [1, 1]
            ], colors: [
                .indigo.opacity(0.15), .purple.opacity(0.1), .blue.opacity(0.15),
                .purple.opacity(0.08), .clear, .cyan.opacity(0.08),
                .blue.opacity(0.1), .indigo.opacity(0.08), .purple.opacity(0.12)
            ])
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    if let data = viewModel.usageData {
                        // Header
                        HStack(spacing: 12) {
                            Image(systemName: "brain.head.profile")
                                .font(.title)
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.purple)

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Claude Usage")
                                    .font(.title2.bold())
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(.green)
                                        .frame(width: 6, height: 6)
                                    Text("Updated \(data.lastUpdated, style: .relative)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .padding(.horizontal)

                        // Gauge cards
                        HStack(spacing: 16) {
                            GlassGaugeCard(
                                title: "Session",
                                subtitle: "5h window",
                                metric: data.sessionUsage,
                                tint: .blue
                            )

                            GlassGaugeCard(
                                title: "Weekly",
                                subtitle: "7 day",
                                metric: data.weeklyUsage,
                                tint: .green
                            )

                            if let sonnet = data.sonnetUsage {
                                GlassGaugeCard(
                                    title: "Sonnet",
                                    subtitle: "7 day",
                                    metric: sonnet,
                                    tint: .orange
                                )
                            }

                            if let opus = data.opusUsage {
                                GlassGaugeCard(
                                    title: "Opus",
                                    subtitle: "7 day",
                                    metric: opus,
                                    tint: .purple
                                )
                            }
                        }
                        .padding(.horizontal)

                        // Reset info cards
                        VStack(spacing: 10) {
                            if let resetsAt = data.sessionUsage.resetsAt {
                                GlassResetRow(label: "Session Reset", resetsAt: resetsAt, icon: "bolt.fill", tint: .blue)
                            }
                            if let resetsAt = data.weeklyUsage.resetsAt {
                                GlassResetRow(label: "Weekly Reset", resetsAt: resetsAt, icon: "calendar", tint: .green)
                            }
                            if let sonnet = data.sonnetUsage, let resetsAt = sonnet.resetsAt {
                                GlassResetRow(label: "Sonnet Reset", resetsAt: resetsAt, icon: "pencil.line", tint: .orange)
                            }
                        }
                        .padding(.horizontal)

                        // Warning
                        if data.sessionUsage.isNearLimit || data.weeklyUsage.isNearLimit {
                            GlassWarningBanner(
                                title: data.sessionUsage.isOverLimit ? "Session Limit Reached" : "Approaching Limit",
                                message: warningMessage(for: data),
                                isOver: data.sessionUsage.isOverLimit
                            )
                            .padding(.horizontal)
                        }

                    } else if viewModel.isLoading {
                        Spacer(minLength: 100)
                        ProgressView("Loading usage data...")
                            .padding(40)
                            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
                        Spacer()
                    } else {
                        Spacer(minLength: 100)
                        ContentUnavailableView(
                            "No Data",
                            systemImage: "chart.bar.xaxis",
                            description: Text("Press ⌘R to refresh or check your configuration.")
                        )
                        Spacer()
                    }
                }
                .padding(.vertical)
            }
        }
        .task {
            if viewModel.usageData == nil && !viewModel.isLoading {
                await viewModel.refreshUsage()
            }
        }
    }

    private func warningMessage(for data: UsageData) -> String {
        if data.sessionUsage.isOverLimit {
            return "You have reached your session limit. Wait for reset."
        } else if data.sessionUsage.isNearLimit {
            return "Session at \(Int(data.sessionUsage.percentage * 100))%"
        } else if data.weeklyUsage.isNearLimit {
            return "Weekly at \(Int(data.weeklyUsage.percentage * 100))%"
        }
        return ""
    }
}

// MARK: - Glass Gauge Card

struct GlassGaugeCard: View {
    let title: String
    let subtitle: String
    let metric: UsageMetric
    let tint: Color

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(tint.opacity(0.15), lineWidth: 8)

                Circle()
                    .trim(from: 0, to: metric.percentage)
                    .stroke(
                        AngularGradient(
                            colors: [tint.opacity(0.6), tint],
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(360 * metric.percentage)
                        ),
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 0) {
                    Text("\(Int(metric.percentage * 100))")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                    Text("%")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 80, height: 80)

            VStack(spacing: 2) {
                Text(title)
                    .font(.caption.bold())
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .glassEffect(.regular.tint(tint.opacity(0.15)), in: RoundedRectangle(cornerRadius: 20))
    }
}

// MARK: - Glass Reset Row

struct GlassResetRow: View {
    let label: String
    let resetsAt: Date
    let icon: String
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
                .foregroundStyle(tint)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.subheadline.weight(.semibold))
                Text(resetsAt, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(resetsAt, style: .time)
                .font(.title3.monospacedDigit().weight(.medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Glass Warning Banner

struct GlassWarningBanner: View {
    let title: String
    let message: String
    let isOver: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(isOver ? .red : .orange)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.bold())
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassEffect(.regular.tint((isOver ? Color.red : .orange).opacity(0.2)), in: RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    UsageDashboardView()
        .environmentObject({
            let vm = UsageViewModel()
            vm.usageData = .placeholder
            vm.isConfigured = true
            return vm
        }())
        .frame(width: 500, height: 500)
}
