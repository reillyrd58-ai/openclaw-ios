import Foundation

/// Manages gateway authentication tokens and connection settings
final class GatewayAuth: @unchecked Sendable {
    nonisolated(unsafe) static let shared = GatewayAuth()

    private let keychain = KeychainHelper.shared
    private let defaults = UserDefaults.standard

    private init() {}

    // MARK: - Gateway URL

    var gatewayURL: String? {
        get { keychain.loadString(key: .gatewayURL) ?? defaults.string(forKey: "gatewayURL") }
        set {
            if let url = newValue {
                try? keychain.save(url, for: .gatewayURL)
                defaults.set(url, forKey: "gatewayURL")
            } else {
                keychain.delete(key: .gatewayURL)
                defaults.removeObject(forKey: "gatewayURL")
            }
        }
    }

    // MARK: - Gateway Token

    var gatewayToken: String? {
        get { keychain.loadString(key: .gatewayToken) ?? defaults.string(forKey: "gatewayToken") }
        set {
            if let token = newValue {
                try? keychain.save(token, for: .gatewayToken)
                defaults.set(token, forKey: "gatewayToken")
            } else {
                keychain.delete(key: .gatewayToken)
                defaults.removeObject(forKey: "gatewayToken")
            }
        }
    }

    // MARK: - Device Token

    var deviceToken: String? {
        get { keychain.loadString(key: .deviceToken) }
        set {
            if let token = newValue {
                try? keychain.save(token, for: .deviceToken)
            } else {
                keychain.delete(key: .deviceToken)
            }
        }
    }

    // MARK: - Connection State

    var hasCredentials: Bool {
        gatewayURL != nil && gatewayToken != nil
    }

    var isConfigured: Bool {
        guard let url = gatewayURL, !url.isEmpty else { return false }
        guard let token = gatewayToken, !token.isEmpty else { return false }
        return url.isValidWebSocketURL
    }

    // MARK: - Clear All

    func clearAll() {
        gatewayURL = nil
        gatewayToken = nil
        deviceToken = nil
    }
}
