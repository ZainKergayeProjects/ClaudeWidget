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

    // MARK: - Claude Code CLI Credentials

    /// Keychain service the Claude Code CLI stores its OAuth login under
    private let claudeCodeService = "Claude Code-credentials"

    /// Whether Claude Code has a login in the keychain. Reads attributes only,
    /// so it never triggers a keychain access prompt.
    public func hasClaudeCodeCredentials() -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: claudeCodeService,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseDataProtectionKeychain as String: false
        ]
        var result: AnyObject?
        return SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess
    }

    /// Read the Claude Code CLI OAuth login.
    ///
    /// Claude Code writes this item with /usr/bin/security, so the item's access
    /// list trusts only that tool and its partition list only Apple tools. Reading
    /// it with SecItemCopyMatching asks for the keychain password on every read,
    /// and Claude Code resets the access list whenever it renews its token. Reading
    /// through the same tool passes both checks without a prompt.
    public func getClaudeCodeCredentials() -> ClaudeCodeCredentials? {
        guard let data = readWithSecurityTool(service: claudeCodeService) else {
            return nil
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let oauth = json["claudeAiOauth"] as? [String: Any],
              let accessToken = oauth["accessToken"] as? String, !accessToken.isEmpty else {
            logger.error("Claude Code credentials have an unexpected format")
            return nil
        }

        // expiresAt is milliseconds since epoch
        let expiresAt = (oauth["expiresAt"] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) }
        logger.info("Found Claude Code credentials")
        return ClaudeCodeCredentials(
            accessToken: accessToken,
            expiresAt: expiresAt,
            subscriptionType: oauth["subscriptionType"] as? String
        )
    }


    /// Runs `security find-generic-password -w` and returns the password data.
    private func readWithSecurityTool(service: String) -> Data? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        process.arguments = ["find-generic-password", "-s", service, "-w"]
        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            logger.error("Failed to run security tool: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        let output = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            logger.info("\(service, privacy: .public) not readable (exit=\(process.terminationStatus))")
            return nil
        }
        // -w prints the password followed by a newline
        guard let text = String(data: output, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        return Data(text.utf8)
    }

    // MARK: - Private Keychain Operations

    // Items live in the data protection keychain under the shared access group
    // declared in both targets' entitlements (the default group when
    // kSecAttrAccessGroup is omitted), so the app and the widget can read them
    // without a password prompt. The legacy file-based login keychain ties items
    // to the creating binary's code signature, which made the widget prompt on
    // every refresh.

    /// Widget extensions must never touch the legacy keychain: any read there prompts.
    private var isAppExtension: Bool {
        Bundle.main.bundleURL.pathExtension == "appex"
    }

    private func baseQuery(key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecUseDataProtectionKeychain as String: true
        ]
    }

    private func save(key: String, value: String) throws {
        guard let data = value.data(using: .utf8) else {
            throw KeychainError.encodingFailed
        }

        delete(key: key)

        var query = baseQuery(key: key)
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock

        let status = SecItemAdd(query as CFDictionary, nil)
        logger.info("Keychain save for \(key): status=\(status)")

        guard status == errSecSuccess else {
            throw KeychainError.saveFailed(status)
        }
    }

    private func get(key: String) -> String? {
        var query = baseQuery(key: key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecSuccess,
           let data = result as? Data,
           let value = String(data: data, encoding: .utf8) {
            return value
        }

        if !isAppExtension, let migrated = migrateFromLegacyKeychain(key: key) {
            return migrated
        }

        logger.info("Keychain get for \(key): not found (status=\(status))")
        return nil
    }

    /// Moves an item saved by older builds from the login keychain into the
    /// data protection keychain. Runs only in the main app.
    private func migrateFromLegacyKeychain(key: String) -> String? {
        var query = baseQuery(key: key)
        query[kSecUseDataProtectionKeychain as String] = false
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else {
            return nil
        }

        do {
            try save(key: key, value: value)
            logger.info("Migrated \(key) from login keychain")
        } catch {
            logger.error("Failed to migrate \(key): \(error.localizedDescription)")
        }
        return value
    }

    private func delete(key: String) {
        SecItemDelete(baseQuery(key: key) as CFDictionary)

        if !isAppExtension {
            var legacy = baseQuery(key: key)
            legacy[kSecUseDataProtectionKeychain as String] = false
            SecItemDelete(legacy as CFDictionary)
        }
    }
}

public struct ClaudeCodeCredentials: Sendable {
    public let accessToken: String
    public let expiresAt: Date?
    public let subscriptionType: String?

    public var isExpired: Bool {
        guard let expiresAt else { return false }
        return Date() >= expiresAt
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
