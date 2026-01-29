import Foundation

public enum APIError: LocalizedError, Sendable {
    case invalidCredentials
    case networkError(String)
    case invalidResponse
    case rateLimited(retryAfter: Int?)
    case serverError(statusCode: Int)
    case decodingError(String)
    case noCredentials
    case unauthorized
    case tokenExpired
    case organizationNotFound
    case unknown(String)

    public var errorDescription: String? {
        switch self {
        case .invalidCredentials:
            return "Invalid credentials. Please reconfigure in the app."
        case .networkError(let message):
            return "Network error: \(message)"
        case .invalidResponse:
            return "Invalid response from server."
        case .rateLimited(let retryAfter):
            if let seconds = retryAfter {
                return "Rate limited. Retry in \(seconds) seconds."
            }
            return "Rate limited. Please wait."
        case .serverError(let code):
            return "Server error: \(code)"
        case .decodingError(let message):
            return "Failed to parse response: \(message)"
        case .noCredentials:
            return "No credentials configured. Open the app to set up."
        case .unauthorized:
            return "Unauthorized. Token may have expired."
        case .tokenExpired:
            return "Token has expired. Please re-authenticate."
        case .organizationNotFound:
            return "Organization not found. Check your configuration."
        case .unknown(let message):
            return "Unknown error: \(message)"
        }
    }

    public var isRetryable: Bool {
        switch self {
        case .networkError, .rateLimited, .serverError:
            return true
        default:
            return false
        }
    }

    public var requiresReconfiguration: Bool {
        switch self {
        case .invalidCredentials, .noCredentials, .unauthorized, .tokenExpired, .organizationNotFound:
            return true
        default:
            return false
        }
    }
}
