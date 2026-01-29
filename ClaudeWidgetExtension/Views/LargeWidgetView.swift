import SwiftUI

struct LargeWidgetView: View {
    let data: UsageData

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "brain.head.profile")
                    .font(.title2)
                    .foregroundStyle(.purple)
                Text("Claude Code Usage")
                    .font(.title2.bold())
                Spacer()
                Text("Updated \(data.lastUpdated, style: .relative)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Divider()

            HStack(spacing: 20) {
                GaugeCard(title: "Session", metric: data.sessionUsage, icon: "bolt.fill")
                GaugeCard(title: "Weekly", metric: data.weeklyUsage, icon: "calendar")
                if let sonnet = data.sonnetUsage {
                    GaugeCard(title: "Sonnet", metric: sonnet, icon: "pencil.line")
                }
                if let opus = data.opusUsage {
                    GaugeCard(title: "Opus", metric: opus, icon: "sparkles")
                }
            }

            Divider()

            VStack(spacing: 8) {
                DetailRow(
                    label: "Session (5h)",
                    percentage: data.sessionUsage.percentage,
                    resetsAt: data.sessionUsage.resetsAt
                )

                DetailRow(
                    label: "Weekly (7d)",
                    percentage: data.weeklyUsage.percentage,
                    resetsAt: data.weeklyUsage.resetsAt
                )

                if let sonnet = data.sonnetUsage {
                    DetailRow(
                        label: "Sonnet (7d)",
                        percentage: sonnet.percentage,
                        resetsAt: sonnet.resetsAt
                    )
                }

                if let opus = data.opusUsage {
                    DetailRow(
                        label: "Opus (7d)",
                        percentage: opus.percentage,
                        resetsAt: opus.resetsAt
                    )
                }
            }

            Spacer()

            HStack {
                if let resetsAt = data.sessionUsage.resetsAt {
                    Image(systemName: "clock.arrow.circlepath")
                    Text("Session resets \(resetsAt, style: .relative)")
                }
                Spacer()
                if data.sessionUsage.isNearLimit {
                    Label("Near Limit", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding()
    }
}

struct GaugeCard: View {
    let title: String
    let metric: UsageMetric
    let icon: String

    var body: some View {
        VStack(spacing: 4) {
            Gauge(value: metric.percentage) {
                Image(systemName: icon)
            } currentValueLabel: {
                Text("\(Int(metric.percentage * 100))%")
                    .font(.caption.bold())
            }
            .gaugeStyle(.accessoryCircular)
            .tint(gaugeGradient)

            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    private var gaugeGradient: Gradient {
        if metric.percentage >= 0.9 {
            return Gradient(colors: [.red, .orange])
        } else if metric.percentage >= 0.7 {
            return Gradient(colors: [.orange, .yellow])
        }
        return Gradient(colors: [.blue.opacity(0.7), .purple])
    }
}

struct DetailRow: View {
    let label: String
    let percentage: Double
    var resetsAt: Date? = nil

    var body: some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text("\(Int(percentage * 100))%")
                .font(.caption.monospacedDigit().bold())
                .foregroundStyle(colorForPercentage)
            ProgressView(value: percentage)
                .frame(width: 60)
                .tint(colorForPercentage)
        }
    }

    private var colorForPercentage: Color {
        if percentage >= 0.9 { return .red }
        if percentage >= 0.7 { return .orange }
        return .green
    }
}

#Preview {
    LargeWidgetView(data: .placeholder)
        .frame(width: 329, height: 345)
}
