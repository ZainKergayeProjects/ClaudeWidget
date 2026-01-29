import Foundation

public struct OrganizationInfo: Codable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let planType: PlanType?

    public init(id: String, name: String, planType: PlanType? = nil) {
        self.id = id
        self.name = name
        self.planType = planType
    }
}

public enum PlanType: String, Codable, Sendable {
    case free = "free"
    case pro = "pro"
    case max = "max"
    case team = "team"
    case enterprise = "enterprise"

    public var displayName: String {
        switch self {
        case .free: return "Free"
        case .pro: return "Pro"
        case .max: return "Max"
        case .team: return "Team"
        case .enterprise: return "Enterprise"
        }
    }
}

public struct CredentialsConfig: Codable, Sendable {
    public let organizationId: String
    public let authMethod: AuthMethod
    public let profileName: String?
    public let createdAt: Date

    public enum AuthMethod: String, Codable, Sendable {
        case oauthToken
        case sessionKey
        case claudeCodeCLI
    }

    public init(
        organizationId: String,
        authMethod: AuthMethod,
        profileName: String? = nil,
        createdAt: Date = Date()
    ) {
        self.organizationId = organizationId
        self.authMethod = authMethod
        self.profileName = profileName
        self.createdAt = createdAt
    }
}
