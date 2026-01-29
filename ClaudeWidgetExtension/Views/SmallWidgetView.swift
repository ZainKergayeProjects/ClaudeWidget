import SwiftUI

struct SmallWidgetView: View {
    let data: UsageData

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "brain.head.profile")
                    .foregroundStyle(.purple)
                Text("Claude")
                    .font(.caption.bold())
                Spacer()
            }

            Spacer()

            Gauge(value: data.sessionUsage.percentage) {
                Text("Session")
            } currentValueLabel: {
                Text("\(Int(data.sessionUsage.percentage * 100))%")
                    .font(.title2.bold())
            }
            .gaugeStyle(.accessoryCircular)
            .scaleEffect(1.5)
            .tint(gaugeGradient(for: data.sessionUsage.percentage))

            Spacer()

            if let resetsAt = data.sessionUsage.resetsAt {
                HStack {
                    Image(systemName: "clock")
                        .font(.caption2)
                    Text("Resets \(resetsAt, style: .relative)")
                        .font(.caption2)
                }
                .foregroundStyle(.secondary)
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

#Preview {
    SmallWidgetView(data: .placeholder)
        .frame(width: 155, height: 155)
}
