import Foundation

// MARK: - Settings View Model

@MainActor
@Observable
final class SettingsViewModel {
    // MARK: - State

    var gatewayURL: String = ""
    var gatewayToken: String = ""
    var config: String = ""
    var configSchema: [String: Any]?
    var nodes: [Node] = []
    var isLoading: Bool = false
    var error: String?
    var successMessage: String?

    // MARK: - Private

    private let gateway = GatewayClient.shared

    // MARK: - Initialization

    init() {
        loadStoredCredentials()
    }

    func loadStoredCredentials() {
        gatewayURL = GatewayAuth.shared.gatewayURL ?? ""
        gatewayToken = GatewayAuth.shared.gatewayToken ?? ""
    }

    // MARK: - Config Actions

    func loadConfig() async {
        isLoading = true
        error = nil

        do {
            let response = try await gateway.send(method: "config.get")

            if response.ok, let payload = response.payload {
                if let configDict = payload.dictionaryValue {
                    let data = try JSONSerialization.data(withJSONObject: configDict, options: [.prettyPrinted, .sortedKeys])
                    config = String(data: data, encoding: .utf8) ?? "{}"
                }
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    func loadConfigSchema() async {
        do {
            let response = try await gateway.send(method: "config.schema")

            if response.ok, let payload = response.payload {
                configSchema = payload.dictionaryValue
            }
        } catch {
            print("[Settings] Failed to load schema: \(error)")
        }
    }

    func applyConfig() async -> Bool {
        error = nil
        successMessage = nil

        // Parse config JSON
        guard let configData = config.data(using: .utf8),
              let configDict = try? JSONSerialization.jsonObject(with: configData) as? [String: Any] else {
            error = "Invalid JSON"
            return false
        }

        do {
            let params: [String: Any] = ["config": configDict]
            let response = try await gateway.request(method: "config.apply", params: params)

            if response.ok {
                successMessage = "Configuration applied successfully"
                return true
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }

        return false
    }

    // MARK: - Nodes Actions

    func loadNodes() async {
        do {
            let response = try await gateway.send(method: "node.list")

            if response.ok, let payload = response.payload {
                if let nodesArray = payload.dictionaryValue?["nodes"] as? [[String: Any]] {
                    let data = try JSONSerialization.data(withJSONObject: nodesArray)
                    let nodeData = try JSONDecoder().decode([NodeData].self, from: data)
                    nodes = nodeData.map { Node.from(data: $0) }
                }
            }
        } catch {
            print("[Settings] Failed to load nodes: \(error)")
        }
    }

    // MARK: - Update Actions

    func triggerUpdate() async -> Bool {
        error = nil
        successMessage = nil

        do {
            let response = try await gateway.send(method: "update.run")

            if response.ok {
                successMessage = "Update triggered. Gateway will restart."
                return true
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }

        return false
    }

    // MARK: - Device Identity

    var deviceId: String {
        DeviceIdentity.shared.deviceId
    }

    var devicePublicKey: String {
        DeviceIdentity.shared.publicKeyBase64
    }

    func resetDeviceIdentity() {
        DeviceIdentity.shared.reset()
    }

    // MARK: - Clear Data

    func clearAllData() {
        GatewayAuth.shared.clearAll()
        gatewayURL = ""
        gatewayToken = ""
        config = ""
    }
}
