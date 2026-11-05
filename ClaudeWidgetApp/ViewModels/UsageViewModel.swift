import Foundation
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

    // Configuration
    @Published var organizationId: String = ""
    @Published var authToken: String = ""
    @Published var authMethod: CredentialsConfig.AuthMethod = .oauthToken

    private var refreshTimer: Timer?

    init() {
        logger.info("UsageViewModel init started")
        checkConfiguration()
        loadCachedData()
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
