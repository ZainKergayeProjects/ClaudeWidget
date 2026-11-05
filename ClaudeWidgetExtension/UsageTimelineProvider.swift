import WidgetKit
import SwiftUI
import os.log
import Security

private let logger = Logger(subsystem: "com.zainkergaye.claudewidget", category: "Widget")

struct UsageTimelineProvider: TimelineProvider {

    typealias Entry = UsageEntry

    func placeholder(in context: Context) -> UsageEntry {
        UsageEntry(date: Date(), usageData: .placeholder, state: .loaded)
    }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        if context.isPreview {
            completion(UsageEntry(date: Date(), usageData: .placeholder, state: .loaded))
            return
        }

        if let cached = SharedDataManager.shared.getValidCachedData() {
            completion(UsageEntry(date: Date(), usageData: cached, state: .loaded))
            return
        }

        completion(UsageEntry(date: Date(), usageData: .placeholder, state: .loading))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        Task {
            await generateTimeline(context: context, completion: completion)
        }
    }

    private func generateTimeline(context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) async {
        let currentDate = Date()

        logger.info("Widget: generateTimeline started")

        // Always try to fetch fresh data first if we have credentials
        let hasCredentials = checkCredentialsAvailable()
        logger.info("Widget: hasCredentials = \(hasCredentials)")

        if hasCredentials {
            do {
                let usageData = try await ClaudeAPIService.shared.fetchAndCache()
                logger.info("Widget: API fetch succeeded")

                var entries: [UsageEntry] = []
                for minuteOffset in stride(from: 0, to: 60, by: 15) {
                    let entryDate = Calendar.current.date(byAdding: .minute, value: minuteOffset, to: currentDate)!
                    entries.append(UsageEntry(date: entryDate, usageData: usageData, state: .loaded))
                }

                // Refresh every 15 minutes for more up-to-date data
                let refreshDate = Calendar.current.date(byAdding: .minute, value: 15, to: currentDate)!
                let timeline = Timeline(entries: entries, policy: .after(refreshDate))
                completion(timeline)
                return

            } catch {
                logger.error("Widget: API fetch failed: \(error.localizedDescription, privacy: .public)")
                // Fall through to cached data
            }
        }

        // Fallback: use cached data if available
        if let cached = SharedDataManager.shared.getCachedUsageData() {
            logger.info("Widget: Using cached data (fallback)")
            let state: WidgetState = cached.isExpired ? .stale : .loaded

            var entries: [UsageEntry] = []
            for minuteOffset in stride(from: 0, to: 60, by: 15) {
                let entryDate = Calendar.current.date(byAdding: .minute, value: minuteOffset, to: currentDate)!
                entries.append(UsageEntry(date: entryDate, usageData: cached.usageData, state: state))
            }

            // Retry sooner if data is stale
            let refreshMinutes = cached.isExpired ? 5 : 15
            let refreshDate = Calendar.current.date(byAdding: .minute, value: refreshMinutes, to: currentDate)!
            let timeline = Timeline(entries: entries, policy: .after(refreshDate))
            completion(timeline)
            return
        }

        // No credentials AND no cached data
        if !hasCredentials {
            logger.warning("Widget: No credentials and no cached data")
            let entry = UsageEntry(date: currentDate, usageData: nil, state: .notConfigured)
            let timeline = Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(300)))
            completion(timeline)
        } else {
            // Has credentials but fetch failed and no cache
            let entry = UsageEntry(date: currentDate, usageData: nil, state: .error("Open app to refresh"))
            let retryDate = Calendar.current.date(byAdding: .minute, value: 5, to: currentDate)!
            let timeline = Timeline(entries: [entry], policy: .after(retryDate))
            completion(timeline)

            SharedDataManager.shared.saveLastError("Widget fetch failed")
        }
    }

    private func checkCredentialsAvailable() -> Bool {
        // Method 1: Check our own keychain (shared between app and widget)
        if let _ = KeychainManager.shared.getOwnCredentials() {
            logger.info("Widget: Found credentials in ClaudeWidget keychain")
            return true
        }

        // Method 2: Check SharedDataManager (App Group)
        if SharedDataManager.shared.hasCredentialsForWidget() {
            logger.info("Widget: Found credentials in SharedDataManager")
            return true
        }

        // Method 3: Check if config exists (orgId configured)
        if SharedDataManager.shared.getConfig() != nil {
            logger.info("Widget: Found config in SharedDataManager")
            return true
        }

        return false
    }

}

struct UsageEntry: TimelineEntry {
    let date: Date
    let usageData: UsageData?
    let state: WidgetState
}

enum WidgetState: Equatable {
    case loading
    case loaded
    case stale
    case notConfigured
    case error(String)
}
