import Foundation
import ServiceManagement
import SwiftUI
import WidgetKit
import os.log

private let logger = Logger(subsystem: "com.zainkergaye.claudewidget", category: "ViewModel")

@MainActor
class UsageViewModel: ObservableObject {
    @Published var usageData: UsageData?
    @Published var isLoading = false
    @Published var error: String?
    @Published var isConfigured = false
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled

    // Configuration
    @Published var organizationId: String = ""
    @Published var authToken: String = ""
    @Published var authMethod: CredentialsConfig.AuthMethod = .oauthToken

    private var refreshTimer: Timer?

    init() {
        logger.info("UsageViewModel init started")
        checkConfiguration()
        loadCachedData()
        enableLaunchAtLoginOnFirstRun()
        startAutoRefresh()
        logger.info("UsageViewModel init completed")
    }

    deinit {
        refreshTimer?.invalidate()
    }

    private func startAutoRefresh() {
        // Auto-refresh on launch
        Task {
            await refreshUsage()
        }

        // Refresh every 15 minutes while the app is running
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 900, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                await self.refreshUsage()
            }
        }
    }

    // MARK: - Launch at Login

    private static let launchAtLoginSetUpKey = "launch_at_login_set_up"

    /// The widget only gets fresh Claude Code tokens while the app runs,
    /// so open at login by default. Done once, so turning it off sticks.
    private func enableLaunchAtLoginOnFirstRun() {
        guard !UserDefaults.standard.bool(forKey: Self.launchAtLoginSetUpKey) else { return }
        setLaunchAtLogin(true)
        UserDefaults.standard.set(true, forKey: Self.launchAtLoginSetUpKey)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            logger.error("Failed to update launch at login: \(error.localizedDescription, privacy: .public)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func checkConfiguration() {
        logger.info("checkConfiguration started")
        isConfigured = KeychainManager.shared.hasValidCredentials()
        logger.info("hasValidCredentials: \(self.isConfigured)")
        if let config = SharedDataManager.shared.getConfig() {
            organizationId = config.organizationId
            authMethod = config.authMethod
            logger.info("Config loaded: orgId=\(config.organizationId)")
        }
        logger.info("checkConfiguration completed")
    }

    func loadCachedData() {
        if let cached = SharedDataManager.shared.getValidCachedData() {
            usageData = cached
        }
    }

    func refreshUsage() async {
        guard isConfigured else {
            error = "Please configure credentials first"
            return
        }

        isLoading = true
        error = nil

        // Claude Code refreshes its own token, so pick up the latest one each time
        if SharedDataManager.shared.getConfig()?.authMethod == .claudeCodeCLI {
            guard let creds = await syncClaudeCodeToken() else {
                error = "Couldn't read your Claude Code login. Run `claude` in Terminal to sign in."
                isLoading = false
                return
            }
            if creds.isExpired {
                error = "Your Claude Code login has expired. Run `claude` in Terminal to refresh it."
                isLoading = false
                return
            }
        }

        do {
            usageData = try await ClaudeAPIService.shared.fetchAndCache()
        } catch let apiError {
            error = apiError.localizedDescription
        }

        isLoading = false
    }

    func saveConfiguration() async -> Bool {
        guard !organizationId.isEmpty, !authToken.isEmpty else {
            error = "Please fill all fields"
            return false
        }

        do {
            switch authMethod {
            case .oauthToken, .claudeCodeCLI:
                try KeychainManager.shared.saveOAuthToken(authToken)
            case .sessionKey:
                try KeychainManager.shared.saveSessionKey(authToken)
            }

            try KeychainManager.shared.saveOrganizationId(organizationId)

            // Also save to App Group for widget access
            switch authMethod {
            case .oauthToken, .claudeCodeCLI:
                SharedDataManager.shared.saveOAuthTokenForWidget(authToken)
            case .sessionKey:
                SharedDataManager.shared.saveSessionKeyForWidget(authToken)
            }

            let config = CredentialsConfig(
                organizationId: organizationId,
                authMethod: authMethod
            )
            SharedDataManager.shared.saveConfig(config)

            isConfigured = true
            WidgetCenter.shared.reloadAllTimelines()

            await refreshUsage()

            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    /// Connect using the Claude Code CLI login from the keychain
    func connectClaudeCode() async -> Bool {
        guard await syncClaudeCodeToken() != nil else {
            logger.info("Claude Code credentials not available")
            return false
        }

        SharedDataManager.shared.saveConfig(CredentialsConfig(organizationId: "", authMethod: .claudeCodeCLI))
        authMethod = .claudeCodeCLI
        organizationId = ""
        isConfigured = true

        await refreshUsage()
        WidgetCenter.shared.reloadAllTimelines()
        return true
    }

    /// Copy the current Claude Code token to where the widget can read it.
    /// Runs off the main thread because macOS may show a keychain access prompt.
    private func syncClaudeCodeToken() async -> ClaudeCodeCredentials? {
        let creds = await Task.detached {
            KeychainManager.shared.getClaudeCodeCredentials()
        }.value
        guard let creds else { return nil }

        try? KeychainManager.shared.saveOAuthToken(creds.accessToken)
        SharedDataManager.shared.saveOAuthTokenForWidget(creds.accessToken)
        return creds
    }

    func detectExistingCredentials() -> Bool {
        logger.info("detectExistingCredentials started")

        // Try own keychain
        if let creds = KeychainManager.shared.getOwnCredentials() {
            logger.info("Found credentials in ClaudeWidget keychain")
            authToken = creds.sessionKey
            organizationId = creds.organizationId
            authMethod = .sessionKey
            return true
        }

        logger.info("No credentials found")
        return false
    }


    func clearConfiguration() {
        KeychainManager.shared.clearAll()
        SharedDataManager.shared.clearCredentialsForWidget()
        SharedDataManager.shared.clearAll()

        organizationId = ""
        authToken = ""
        usageData = nil
        isConfigured = false

        WidgetCenter.shared.reloadAllTimelines()
    }
}
