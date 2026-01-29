import SwiftUI

struct MediumWidgetView: View {
    let data: UsageData

    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 4) {
                Gauge(value: data.sessionUsage.percentage) {
                    Text("Session")
                } currentValueLabel: {
                    Text("\(Int(data.sessionUsage.percentage * 100))%")
                        .font(.title3.bold())
                }
                .gaugeStyle(.accessoryCircular)
                .scaleEffect(1.3)
                .tint(gaugeGradient(for: data.sessionUsage.percentage))

                Text("Session")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: "brain.head.profile")
                        .foregroundStyle(.purple)
                    Text("Claude Usage")
                        .font(.headline)
                }

                UsageRow(label: "Weekly", percentage: data.weeklyUsage.percentage, icon: "calendar")

                if let sonnet = data.sonnetUsage {
                    UsageRow(label: "Sonnet", percentage: sonnet.percentage, icon: "pencil.line")
                }

                if let opus = data.opusUsage {
                    UsageRow(label: "Opus", percentage: opus.percentage, icon: "sparkles")
                }

                Spacer()

                if let resetsAt = data.sessionUsage.resetsAt {
                    HStack {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.caption2)
                        Text("Session resets \(resetsAt, style: .relative)")
                            .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
    }

    private func gaugeGradient(for percentage: Double) -> Gradient {
        if percentage >= 0.9 {
            return Gradient(colors: [.red, .orange])
        } else if percentage >= 0.7 {
            return Gradient(colors: [.orange, .yellow])
        } else {
            return Gradient(colors: [.green, .blue])
        }
    }
}

struct UsageRow: View {
    let label: String
    let percentage: Double
    let icon: String

    var body: some View {
        HStack {
            Image(systemName: icon)
                .frame(width: 16)
                .foregroundStyle(.secondary)
            Text(label)
                .font(.caption)
            Spacer()
            Text("\(Int(percentage * 100))%")
                .font(.caption.bold())
                .foregroundStyle(colorForPercentage(percentage))

            ProgressView(value: percentage)
                .frame(width: 40)
                .tint(colorForPercentage(percentage))
        }
    }

    private func colorForPercentage(_ p: Double) -> Color {
        if p >= 0.9 { return .red }
        if p >= 0.7 { return .orange }
        return .green
    }
}

#Preview {
    MediumWidgetView(data: .placeholder)
        .frame(width: 329, height: 155)
}
