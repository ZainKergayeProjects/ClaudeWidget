import WidgetKit
import SwiftUI

struct UsageWidget: Widget {
    let kind: String = "UsageWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: UsageTimelineProvider()) { entry in
            UsageWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Claude Usage")
        .description("Monitor your Claude Code API usage.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct UsageWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    var entry: UsageTimelineProvider.Entry

    var body: some View {
        switch entry.state {
        case .notConfigured:
            NotConfiguredView()
        case .loading:
            LoadingView()
        case .error(let message):
            ErrorView(message: message)
        case .loaded, .stale:
            if let data = entry.usageData {
                contentView(for: data)
                    .opacity(entry.state == .stale ? 0.7 : 1.0)
            } else {
                ErrorView(message: "No data available")
            }
        }
    }

    @ViewBuilder
    private func contentView(for data: UsageData) -> some View {
        switch family {
        case .systemSmall:
            SmallWidgetView(data: data)
        case .systemMedium:
            MediumWidgetView(data: data)
        case .systemLarge:
            LargeWidgetView(data: data)
        @unknown default:
            SmallWidgetView(data: data)
        }
    }
}

struct NotConfiguredView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "arrow.clockwise.circle")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("Open App to Refresh")
                .font(.headline)
            Text("Widget data is cached by the main app")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 8) {
            ProgressView()
            Text("Loading...")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct ErrorView: View {
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text("Error")
                .font(.headline)
            Text(message)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .padding()
    }
}

#Preview(as: .systemSmall) {
    UsageWidget()
} timeline: {
    UsageEntry(date: .now, usageData: .placeholder, state: .loaded)
}

#Preview(as: .systemMedium) {
    UsageWidget()
} timeline: {
    UsageEntry(date: .now, usageData: .placeholder, state: .loaded)
}

#Preview(as: .systemLarge) {
    UsageWidget()
} timeline: {
    UsageEntry(date: .now, usageData: .placeholder, state: .loaded)
}
