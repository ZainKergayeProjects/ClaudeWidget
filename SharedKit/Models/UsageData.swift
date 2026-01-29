import Foundation

// MARK: - API Response Models

public struct APIUsageResponse: Codable {
    public let data: UsageData

    public init(data: UsageData) {
        self.data = data
    }
}

public struct UsageData: Codable, Sendable {
    public let sessionUsage: UsageMetric
    public let weeklyUsage: UsageMetric
    public let monthlyUsage: UsageMetric?
    public let opusUsage: UsageMetric?
    public let sonnetUsage: UsageMetric?
    public let lastUpdated: Date

    // Legacy: single resetsAt for backward compat
    public var resetsAt: Date {
        return sessionUsage.resetsAt ?? weeklyUsage.resetsAt ?? Date().addingTimeInterval(3600)
    }

    public init(
        sessionUsage: UsageMetric,
        weeklyUsage: UsageMetric,
        monthlyUsage: UsageMetric? = nil,
        opusUsage: UsageMetric? = nil,
        sonnetUsage: UsageMetric? = nil,
        lastUpdated: Date = Date()
    ) {
        self.sessionUsage = sessionUsage
        self.weeklyUsage = weeklyUsage
        self.monthlyUsage = monthlyUsage
        self.opusUsage = opusUsage
        self.sonnetUsage = sonnetUsage
        self.lastUpdated = lastUpdated
    }

    public static let placeholder = UsageData(
        sessionUsage: UsageMetric(percentage: 0.07, resetsAt: Date().addingTimeInterval(3600 * 4)),
        weeklyUsage: UsageMetric(percentage: 0.59, resetsAt: Date().addingTimeInterval(3600 * 5)),
        monthlyUsage: nil,
        opusUsage: nil,
        sonnetUsage: UsageMetric(percentage: 0.11, resetsAt: Date().addingTimeInterval(3600 * 24 * 4))
    )

    public static let nearLimit = UsageData(
        sessionUsage: UsageMetric(percentage: 0.85, resetsAt: Date().addingTimeInterval(3600)),
        weeklyUsage: UsageMetric(percentage: 0.90, resetsAt: Date().addingTimeInterval(7200)),
        monthlyUsage: nil,
        opusUsage: UsageMetric(percentage: 0.80, resetsAt: Date().addingTimeInterval(3600 * 24)),
        sonnetUsage: nil
    )
}

public struct UsageMetric: Codable, Sendable {
    public let percentage: Double
    public let resetsAt: Date?

    // Convenience computed properties
    public var used: Double { percentage * 100 }
    public var limit: Double { 100 }

    public init(percentage: Double, resetsAt: Date? = nil) {
        self.percentage = percentage
        self.resetsAt = resetsAt
    }

    // Legacy init for backward compat
    public init(used: Double, limit: Double, percentage: Double) {
        self.percentage = percentage
        self.resetsAt = nil
    }

    public init(used: Double, limit: Double) {
        self.percentage = limit > 0 ? used / limit : 0
        self.resetsAt = nil
    }

    public var remainingPercentage: Double {
        return max(0, 1.0 - percentage)
    }

    public var isNearLimit: Bool {
        return percentage >= 0.8
    }

    public var isOverLimit: Bool {
        return percentage >= 1.0
    }

    public var statusColor: UsageStatusColor {
        if percentage >= 0.9 { return .critical }
        if percentage >= 0.7 { return .warning }
        return .normal
    }
}

public enum UsageStatusColor: String, Codable, Sendable {
    case normal
    case warning
    case critical
}

public struct CachedUsageData: Codable {
    public let usageData: UsageData
    public let cachedAt: Date
    public let expiresAt: Date

    public init(usageData: UsageData, cachedAt: Date = Date(), ttlMinutes: Int = 15) {
        self.usageData = usageData
        self.cachedAt = cachedAt
        self.expiresAt = cachedAt.addingTimeInterval(TimeInterval(ttlMinutes * 60))
    }

    public var isExpired: Bool {
        return Date() > expiresAt
    }

    public var isStale: Bool {
        return Date() > cachedAt.addingTimeInterval(7200)
    }
}
