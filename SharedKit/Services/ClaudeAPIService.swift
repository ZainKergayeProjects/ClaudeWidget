import Foundation
import os.log

private let logger = Logger(subsystem: "com.zainkergaye.claudewidget", category: "API")

public actor ClaudeAPIService {

    public static let shared = ClaudeAPIService()

    private let baseURL = "https://api.anthropic.com"
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
    }

    // MARK: - Public API

    public func fetchUsage() async throws -> UsageData {
        // Try to get config from SharedDataManager first
        var organizationId: String
        var token: String

        if let config = SharedDataManager.shared.getConfig(), config.authMethod == .claudeCodeCLI {
            guard let oauthToken = SharedDataManager.shared.getOAuthTokenForWidget() else {
                throw APIError.noCredentials
            }
            return try await fetchOAuthUsage(token: oauthToken)
        } else if let config = SharedDataManager.shared.getConfig() {
            organizationId = config.organizationId
            guard let authToken = getAuthToken(for: config.authMethod) else {
                throw APIError.noCredentials
            }
            token = authToken
        } else if let creds = KeychainManager.shared.getOwnCredentials() {
            // Use our own keychain (shared between app and widget)
            organizationId = creds.organizationId
            token = creds.sessionKey
        } else {
            throw APIError.noCredentials
        }

        let url = URL(string: "\(baseURL)/api/organizations/\(organizationId)/usage")!

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.addValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue("2024-01-01", forHTTPHeaderField: "anthropic-version")

        return try await perform(request)
    }

    /// Usage for a Claude Code CLI login (the same endpoint Claude Code's /usage uses)
    private func fetchOAuthUsage(token: String) async throws -> UsageData {
        var request = URLRequest(url: URL(string: "\(baseURL)/api/oauth/usage")!)
        request.httpMethod = "GET"
        request.addValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.addValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")

        return try await perform(request)
    }

    private func perform(_ request: URLRequest) async throws -> UsageData {
        do {
            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }

            switch httpResponse.statusCode {
            case 200:
                return try parseUsageResponse(data)
            case 401:
                throw APIError.unauthorized
            case 403:
                throw APIError.invalidCredentials
            case 404:
                throw APIError.organizationNotFound
            case 429:
                let retryAfter = httpResponse.value(forHTTPHeaderField: "Retry-After")
                    .flatMap { Int($0) }
                throw APIError.rateLimited(retryAfter: retryAfter)
            case 500...599:
                throw APIError.serverError(statusCode: httpResponse.statusCode)
            default:
                throw APIError.serverError(statusCode: httpResponse.statusCode)
            }
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.networkError(error.localizedDescription)
        }
    }

    public func fetchAndCache() async throws -> UsageData {
        let usageData = try await fetchUsage()
        let cached = CachedUsageData(usageData: usageData, ttlMinutes: 15)
        SharedDataManager.shared.saveCachedUsageData(cached)
        SharedDataManager.shared.saveLastError(nil)
        return usageData
    }

    // MARK: - Private Helpers

    private func getAuthToken(for method: CredentialsConfig.AuthMethod) -> String? {
        // First try SharedDataManager (for widget access via file/UserDefaults)
        switch method {
        case .oauthToken, .claudeCodeCLI:
            if let token = SharedDataManager.shared.getOAuthTokenForWidget() {
                return token
            }
            if let token = KeychainManager.shared.getOAuthToken() {
                return token
            }
        case .sessionKey:
            if let key = SharedDataManager.shared.getSessionKeyForWidget() {
                return key
            }
            if let key = KeychainManager.shared.getSessionKey() {
                return key
            }
        }

        // Try our own shared keychain credentials
        if let creds = KeychainManager.shared.getOwnCredentials() {
            return creds.sessionKey
        }

        return nil
    }

    private func parseUsageResponse(_ data: Data) throws -> UsageData {
        // Try to parse the response - adapt based on actual API format
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        // Try parsing with custom format first
        if let usage = try? parseClaudeUsageFormat(data) {
            return usage
        }

        // Fallback to standard format
        do {
            let response = try decoder.decode(APIUsageResponse.self, from: data)
            return response.data
        } catch {
            throw APIError.decodingError(error.localizedDescription)
        }
    }

    private func parseClaudeUsageFormat(_ data: Data) throws -> UsageData? {
        // Parse the usage API response format
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        // Debug: log raw response
        if let jsonString = String(data: data, encoding: .utf8) {
            logger.error("RAW API RESPONSE: \(jsonString, privacy: .public)")
        }

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        func parseMetric(_ key: String) -> UsageMetric? {
            guard let metric = json[key] as? [String: Any],
                  let utilization = metric["utilization"] as? Double else {
                return nil
            }

            // API returns utilization as percentage (e.g. 7.0 = 7%, 59.0 = 59%)
            let percentage = utilization / 100.0

            // Each metric has its own resets_at
            var resetsAt: Date? = nil
            if let dateString = metric["resets_at"] as? String {
                resetsAt = isoFormatter.date(from: dateString)
            }

            logger.info("Metric \(key, privacy: .public): utilization=\(utilization)%, percentage=\(percentage), resetsAt=\(String(describing: resetsAt), privacy: .public)")

            return UsageMetric(percentage: percentage, resetsAt: resetsAt)
        }

        guard let sessionMetric = parseMetric("five_hour") ?? parseMetric("session"),
              let weeklyMetric = parseMetric("seven_day") ?? parseMetric("weekly") else {
            return nil
        }

        return UsageData(
            sessionUsage: sessionMetric,
            weeklyUsage: weeklyMetric,
            monthlyUsage: parseMetric("monthly"),
            opusUsage: parseMetric("seven_day_opus") ?? parseMetric("opus"),
            sonnetUsage: parseMetric("seven_day_sonnet") ?? parseMetric("sonnet")
        )
    }
}
