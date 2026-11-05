import Foundation
import Security
import os.log

public final class KeychainManager: @unchecked Sendable {

    public static let shared = KeychainManager()

    private let service = "com.zainkergaye.claudewidget.shared"
    private let logger = Logger(subsystem: "com.zainkergaye.claudewidget", category: "Keychain")

    private enum Keys {
        static let oauthToken = "oauth_token"
        static let sessionKey = "session_key"
        static let organizationId = "organization_id"
        static let refreshToken = "refresh_token"
    }

    private init() {}

    // MARK: - Public API

    public func saveOAuthToken(_ token: String) throws {
        try save(key: Keys.oauthToken, value: token)
    }

    public func getOAuthToken() -> String? {
        return get(key: Keys.oauthToken)
    }

    public func saveSessionKey(_ key: String) throws {
        try save(key: Keys.sessionKey, value: key)
    }

    public func getSessionKey() -> String? {
        return get(key: Keys.sessionKey)
    }

    public func saveOrganizationId(_ id: String) throws {
        try save(key: Keys.organizationId, value: id)
    }

    public func getOrganizationId() -> String? {
        return get(key: Keys.organizationId)
    }

    public func saveRefreshToken(_ token: String) throws {
        try save(key: Keys.refreshToken, value: token)
    }

    public func getRefreshToken() -> String? {
        return get(key: Keys.refreshToken)
    }

    public func clearAll() {
        delete(key: Keys.oauthToken)
        delete(key: Keys.sessionKey)
        delete(key: Keys.organizationId)
        delete(key: Keys.refreshToken)
    }

    public func hasValidCredentials() -> Bool {
        return getOAuthToken() != nil || getSessionKey() != nil
    }

    /// Get credentials from our own keychain (works in both app and widget)
    public func getOwnCredentials() -> (sessionKey: String, organizationId: String)? {
        logger.info("getOwnCredentials called")

        guard let sessionKey = getSessionKey(), !sessionKey.isEmpty else {
            logger.info("No session key found in our keychain")
            return nil
        }

        guard let orgId = getOrganizationId(), !orgId.isEmpty else {
            logger.info("No organization ID found in our keychain")
            return nil
        }

        logger.info("Found credentials in our own keychain")
        return (sessionKey: sessionKey, organizationId: orgId)
    }


    // MARK: - Private Keychain Operations

    private func save(key: String, value: String) throws {
        guard let data = value.data(using: .utf8) else {
            throw KeychainError.encodingFailed
        }

        delete(key: key)

        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]

        // Try to use shared access - use data protection keychain set to false
        // This stores in the login keychain which is more accessible
        query[kSecUseDataProtectionKeychain as String] = false

        let status = SecItemAdd(query as CFDictionary, nil)
        logger.info("Keychain save for \(key): status=\(status)")

        guard status == errSecSuccess else {
            throw KeychainError.saveFailed(status)
        }
    }

    private func get(key: String) -> String? {
        // First try without data protection keychain (login keychain)
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseDataProtectionKeychain as String: false
        ]

        var result: AnyObject?
        var status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecSuccess,
           let data = result as? Data,
           let value = String(data: data, encoding: .utf8) {
            logger.info("Found \(key) in login keychain")
            return value
        }

        // Fallback: try with data protection keychain
        query[kSecUseDataProtectionKeychain as String] = true
        status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecSuccess,
           let data = result as? Data,
           let value = String(data: data, encoding: .utf8) {
            logger.info("Found \(key) in data protection keychain")
            return value
        }

        logger.info("Keychain get for \(key): not found (status=\(status))")
        return nil
    }

    private func delete(key: String) {
        // Delete from login keychain
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecUseDataProtectionKeychain as String: false
        ]
        SecItemDelete(query as CFDictionary)

        // Also delete from data protection keychain
        query[kSecUseDataProtectionKeychain as String] = true
        SecItemDelete(query as CFDictionary)
    }
}

public enum KeychainError: LocalizedError {
    case encodingFailed
    case saveFailed(OSStatus)
    case notFound

    public var errorDescription: String? {
        switch self {
        case .encodingFailed:
            return "Failed to encode value"
        case .saveFailed(let status):
            return "Keychain save failed with status: \(status)"
        case .notFound:
            return "Item not found in keychain"
        }
    }
}
