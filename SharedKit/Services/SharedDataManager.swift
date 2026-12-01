import Foundation
import WidgetKit
import os.log

private let logger = Logger(subsystem: "com.zainkergaye.claudewidget", category: "SharedData")

public final class SharedDataManager: @unchecked Sendable {

    public static let shared = SharedDataManager()

    private let suiteName = "BRD7H5ZT36.com.zainkergaye.claudewidget"
    private let cachedDataKey = "cached_usage_data"
    private let configKey = "credentials_config"
    private let lastErrorKey = "last_error"
    private let lastRefreshKey = "last_refresh"

    private var userDefaults: UserDefaults? {
        let defaults = UserDefaults(suiteName: suiteName)
        if defaults == nil {
            logger.error("DEBUG: Failed to create UserDefaults with suiteName: \(self.suiteName)")
        } else {
            logger.error("DEBUG: UserDefaults OK for suiteName: \(self.suiteName)")
        }
        return defaults
    }

    private var sharedContainerURL: URL? {
        let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: suiteName)
        if let url = url {
            logger.error("DEBUG: App Group container URL: \(url.path, privacy: .public)")
        } else {
            logger.error("DEBUG: Failed to get App Group container URL for: \(self.suiteName, privacy: .public)")
        }
        return url
    }

    private var credentialsFileURL: URL? {
        sharedContainerURL?.appendingPathComponent("widget_credentials.json")
    }

    private var applicationSupportCredentialsURL: URL? {
        guard let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let folder = appSupport.appendingPathComponent("ClaudeWidget")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("credentials.json")
    }

    private init() {}

    // MARK: - Usage Data

    public func saveCachedUsageData(_ data: CachedUsageData) {
        guard let defaults = userDefaults else {
            logger.error("DEBUG: saveCachedUsageData - userDefaults is nil")
            return
        }

        if let encoded = try? JSONEncoder().encode(data) {
            defaults.set(encoded, forKey: cachedDataKey)
            defaults.set(Date(), forKey: lastRefreshKey)
            defaults.synchronize()
            logger.error("DEBUG: saveCachedUsageData - saved \(encoded.count, privacy: .public) bytes")

            WidgetCenter.shared.reloadTimelines(ofKind: "UsageWidget")
        } else {
            logger.error("DEBUG: saveCachedUsageData - failed to encode")
        }
    }

    public func getCachedUsageData() -> CachedUsageData? {
        logger.error("DEBUG: getCachedUsageData called")
        guard let defaults = userDefaults else {
            logger.error("DEBUG: getCachedUsageData - userDefaults is nil")
            return nil
        }
        guard let data = defaults.data(forKey: cachedDataKey) else {
            logger.error("DEBUG: getCachedUsageData - no data for key: \(self.cachedDataKey, privacy: .public)")
            return nil
        }
        logger.error("DEBUG: getCachedUsageData - found \(data.count, privacy: .public) bytes")
        guard let cached = try? JSONDecoder().decode(CachedUsageData.self, from: data) else {
            logger.error("DEBUG: getCachedUsageData - failed to decode")
            return nil
        }
        logger.error("DEBUG: getCachedUsageData - success")
        return cached
    }

    public func getValidCachedData() -> UsageData? {
        guard let cached = getCachedUsageData(), !cached.isExpired else {
            return nil
        }
        return cached.usageData
    }

    public func getLastRefresh() -> Date? {
        return userDefaults?.object(forKey: lastRefreshKey) as? Date
    }

    // MARK: - Configuration

    public func saveConfig(_ config: CredentialsConfig) {
        guard let defaults = userDefaults else { return }

        if let encoded = try? JSONEncoder().encode(config) {
            defaults.set(encoded, forKey: configKey)
            defaults.synchronize()
        }
    }

    public func getConfig() -> CredentialsConfig? {
        guard let defaults = userDefaults,
              let data = defaults.data(forKey: configKey),
              let config = try? JSONDecoder().decode(CredentialsConfig.self, from: data) else {
            return nil
        }
        return config
    }

    // MARK: - Credentials Storage (for widget access)
    // Use UserDefaults as PRIMARY storage (more reliable for widgets)
    // File-based storage as backup

    private let sessionKeyKey = "session_key_secure"
    private let oauthTokenKey = "oauth_token_secure"

    public func saveSessionKeyForWidget(_ key: String) {
        // Save to UserDefaults (primary - works reliably with App Group)
        if let defaults = userDefaults {
            defaults.set(key, forKey: sessionKeyKey)
            defaults.synchronize()
            logger.info("Saved sessionKey to UserDefaults")
        }
        // Also save to file as backup
        saveCredentialToFile(key: "sessionKey", value: key)
    }

    public func getSessionKeyForWidget() -> String? {
        logger.error("DEBUG: getSessionKeyForWidget called")

        // Try file-based storage FIRST (more reliable for widgets on macOS)
        // UserDefaults with App Groups has issues on macOS widgets
        if let key = getCredentialFromFile(key: "sessionKey") {
            logger.error("DEBUG: Found sessionKey in file")
            return key
        }

        // Fallback to UserDefaults (works for main app, may fail for widget)
        if let defaults = userDefaults {
            // Try as String
            if let key = defaults.string(forKey: sessionKeyKey), !key.isEmpty {
                logger.error("DEBUG: Found sessionKey in UserDefaults (string)")
                return key
            }
            // Try as Data
            if let data = defaults.data(forKey: sessionKeyKey),
               let key = String(data: data, encoding: .utf8), !key.isEmpty {
                logger.error("DEBUG: Found sessionKey in UserDefaults (data)")
                return key
            }
        }

        logger.error("DEBUG: sessionKey not found anywhere")
        return nil
    }

    public func saveOAuthTokenForWidget(_ token: String) {
        // Save to UserDefaults (primary - works reliably with App Group)
        if let defaults = userDefaults {
            defaults.set(token, forKey: oauthTokenKey)
            defaults.synchronize()
            logger.info("Saved oauthToken to UserDefaults")
        }
        // Also save to file as backup
        saveCredentialToFile(key: "oauthToken", value: token)
    }

    public func getOAuthTokenForWidget() -> String? {
        logger.error("DEBUG: getOAuthTokenForWidget called")

        // Try file-based storage FIRST (more reliable for widgets on macOS)
        if let token = getCredentialFromFile(key: "oauthToken") {
            logger.error("DEBUG: Found oauthToken in file")
            return token
        }

        // Fallback to UserDefaults (works for main app, may fail for widget)
        if let defaults = userDefaults {
            // Try as String
            if let token = defaults.string(forKey: oauthTokenKey), !token.isEmpty {
                logger.error("DEBUG: Found oauthToken in UserDefaults (string)")
                return token
            }
            // Try as Data
            if let data = defaults.data(forKey: oauthTokenKey),
               let token = String(data: data, encoding: .utf8), !token.isEmpty {
                logger.error("DEBUG: Found oauthToken in UserDefaults (data)")
                return token
            }
        }

        logger.error("DEBUG: oauthToken not found anywhere")
        return nil
    }

    public func hasCredentialsForWidget() -> Bool {
        let hasSession = getSessionKeyForWidget() != nil
        let hasOAuth = getOAuthTokenForWidget() != nil
        logger.info("hasCredentialsForWidget: session=\(hasSession), oauth=\(hasOAuth)")
        return hasSession || hasOAuth
    }

    public func clearCredentialsForWidget() {
        // Clear from UserDefaults
        if let defaults = userDefaults {
            defaults.removeObject(forKey: sessionKeyKey)
            defaults.removeObject(forKey: oauthTokenKey)
            defaults.synchronize()
        }
        // Clear files
        if let url = credentialsFileURL {
            try? FileManager.default.removeItem(at: url)
        }
        if let url = applicationSupportCredentialsURL {
            try? FileManager.default.removeItem(at: url)
        }
        let fallbackURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claudewidget_credentials.json")
        try? FileManager.default.removeItem(at: fallbackURL)
    }

    // MARK: - File-based Credential Storage

    private func saveCredentialToFile(key: String, value: String) {
        logger.info("saveCredentialToFile: key=\(key), valueLength=\(value.count)")

        // Try App Group container first
        if let url = credentialsFileURL {
            logger.info("Trying App Group container: \(url.path)")
            var credentials = loadCredentialsFile(from: url) ?? [:]
            credentials[key] = value
            if saveCredentialsFile(credentials, to: url) {
                logger.info("Saved \(key) to App Group file")
                return
            }
        }

        // Try Application Support
        if let url = applicationSupportCredentialsURL {
            logger.info("Trying Application Support: \(url.path)")
            var credentials = loadCredentialsFile(from: url) ?? [:]
            credentials[key] = value
            if saveCredentialsFile(credentials, to: url) {
                logger.info("Saved \(key) to Application Support")
                return
            }
        }

        // Fallback to home directory
        let fallbackURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claudewidget_credentials.json")
        logger.info("Trying fallback: \(fallbackURL.path)")
        var credentials = loadCredentialsFile(from: fallbackURL) ?? [:]
        credentials[key] = value
        if saveCredentialsFile(credentials, to: fallbackURL) {
            logger.info("Saved \(key) to fallback file")
        } else {
            logger.error("Failed to save credentials anywhere!")
        }
    }

    private func getCredentialFromFile(key: String) -> String? {
        logger.error("DEBUG: getCredentialFromFile called for key: \(key, privacy: .public)")

        // Try App Group container first
        if let url = credentialsFileURL {
            logger.error("DEBUG: Trying App Group file: \(url.path, privacy: .public)")
            if let credentials = loadCredentialsFile(from: url),
               let value = credentials[key] {
                logger.error("DEBUG: Found \(key, privacy: .public) in App Group container")
                return value
            } else {
                logger.error("DEBUG: Not found in App Group container")
            }
        } else {
            logger.error("DEBUG: credentialsFileURL is nil")
        }

        // Try Application Support
        if let url = applicationSupportCredentialsURL {
            logger.error("DEBUG: Trying Application Support: \(url.path, privacy: .public)")
            if let credentials = loadCredentialsFile(from: url),
               let value = credentials[key] {
                logger.error("DEBUG: Found \(key, privacy: .public) in Application Support")
                return value
            }
        }

        // Fallback to home directory
        let fallbackURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".claudewidget_credentials.json")
        logger.error("DEBUG: Trying fallback: \(fallbackURL.path, privacy: .public)")
        if let credentials = loadCredentialsFile(from: fallbackURL),
           let value = credentials[key] {
            logger.error("DEBUG: Found \(key, privacy: .public) in fallback file")
            return value
        }

        logger.error("DEBUG: Credential \(key, privacy: .public) not found in any location")
        return nil
    }

    private func loadCredentialsFile(from url: URL) -> [String: String]? {
        logger.error("DEBUG: loadCredentialsFile trying: \(url.path, privacy: .public)")

        // Try to read directly - don't use fileExists which can hang in sandbox
        do {
            let data = try Data(contentsOf: url)
            logger.error("DEBUG: Read \(data.count, privacy: .public) bytes from file")

            let dict = try JSONDecoder().decode([String: String].self, from: data)
            logger.error("DEBUG: Successfully decoded \(dict.count, privacy: .public) keys")
            return dict
        } catch {
            logger.error("DEBUG: loadCredentialsFile error: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private func saveCredentialsFile(_ credentials: [String: String], to url: URL) -> Bool {
        guard let data = try? JSONEncoder().encode(credentials) else {
            logger.error("Failed to encode credentials")
            return false
        }
        do {
            try data.write(to: url)
            // Set file to be readable by all (for widget access during development)
            try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: url.path)
            logger.error("DEBUG: Successfully wrote credentials to \(url.path, privacy: .public)")
            return true
        } catch {
            logger.error("Failed to write credentials: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    // MARK: - Error State

    public func saveLastError(_ error: String?) {
        guard let defaults = userDefaults else { return }
        defaults.set(error, forKey: lastErrorKey)
        defaults.synchronize()
    }

    public func getLastError() -> String? {
        return userDefaults?.string(forKey: lastErrorKey)
    }

    // MARK: - Clear

    public func clearAll() {
        guard let defaults = userDefaults else { return }
        defaults.removeObject(forKey: cachedDataKey)
        defaults.removeObject(forKey: configKey)
        defaults.removeObject(forKey: lastErrorKey)
        defaults.removeObject(forKey: lastRefreshKey)
        defaults.removeObject(forKey: sessionKeyKey)
        defaults.removeObject(forKey: oauthTokenKey)
        defaults.synchronize()

        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Widget Refresh

    public func requestWidgetRefresh() {
        WidgetCenter.shared.reloadTimelines(ofKind: "UsageWidget")
    }
}
