import Foundation

// MARK: - Connection State

enum ConnectionState: Equatable {
    case disconnected
    case connecting
    case waitingForChallenge
    case authenticating
    case waitingForPairing(requestId: String)
    case connected

    var isConnected: Bool {
        self == .connected
    }

    var statusText: String {
        switch self {
        case .disconnected:
            return "Disconnected"
        case .connecting:
            return "Connecting..."
        case .waitingForChallenge:
            return "Waiting for challenge..."
        case .authenticating:
            return "Authenticating..."
        case .waitingForPairing:
            return "Waiting for pairing approval..."
        case .connected:
            return "Connected"
        }
    }
}

// MARK: - Gateway Client

@MainActor
final class GatewayClient: ObservableObject {
    static let shared = GatewayClient()

    // MARK: - Published State

    @Published private(set) var connectionState: ConnectionState = .disconnected
    @Published private(set) var lastError: String?

    // MARK: - Event Handlers

    var onChatEvent: ((String, AnyCodable?) -> Void)?
    var onExecApprovalRequested: ((ExecApprovalRequest) -> Void)?
    var onLogEntry: ((LogEntry) -> Void)?

    // MARK: - Private Properties

    private var webSocketTask: URLSessionWebSocketTask?
    private var session: URLSession?
    private var pendingRequests: [String: CheckedContinuation<GatewayResponse, Error>] = [:]
    private var reconnectAttempts = 0
    private var maxReconnectAttempts = 10
    private var isReconnecting = false
    private var receiveTask: Task<Void, Never>?
    private var pingTask: Task<Void, Never>?
    private var currentChallenge: ConnectChallenge?

    private init() {}

    // MARK: - Connection Management

    func connect() async {
        guard connectionState == .disconnected else {
            print("[Gateway DEBUG] connect() skipped — state is \(connectionState)")
            return
        }

        guard let urlString = GatewayAuth.shared.gatewayURL,
              let url = URL(string: urlString) else {
            lastError = "Invalid gateway URL"
            print("[Gateway DEBUG] invalid URL: \(GatewayAuth.shared.gatewayURL ?? "nil")")
            return
        }

        guard GatewayAuth.shared.gatewayToken != nil else {
            lastError = "No gateway token configured"
            print("[Gateway DEBUG] no token configured")
            return
        }

        print("[Gateway DEBUG] connecting to \(urlString)")
        connectionState = .connecting
        lastError = nil

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        session = URLSession(configuration: config)

        webSocketTask = session?.webSocketTask(with: url)
        webSocketTask?.resume()

        connectionState = .waitingForChallenge
        print("[Gateway DEBUG] WebSocket task resumed, waiting for challenge")

        // Start receive loop
        receiveTask = Task { [weak self] in
            await self?.receiveLoop()
        }
    }

    func disconnect() {
        receiveTask?.cancel()
        pingTask?.cancel()
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        session = nil
        connectionState = .disconnected
        pendingRequests.removeAll()
        currentChallenge = nil
    }

    func reconnect() async {
        disconnect()
        try? await Task.sleep(nanoseconds: 500_000_000)
        await connect()
    }

    // MARK: - Receive Loop

    private func receiveLoop() async {
        guard let task = webSocketTask else {
            print("[Gateway DEBUG] receiveLoop: no webSocketTask")
            return
        }

        print("[Gateway DEBUG] receiveLoop started")
        while !Task.isCancelled {
            do {
                let message = try await task.receive()
                print("[Gateway DEBUG] receiveLoop: got message")
                await handleMessage(message)
            } catch {
                if !Task.isCancelled {
                    // Check the closeCode/reason from the WebSocket task
                    let closeReason = task.closeReason.flatMap { String(data: $0, encoding: .utf8) }
                    let closeCode = task.closeCode
                    let enrichedError: Error
                    if let reason = closeReason, !reason.isEmpty {
                        enrichedError = GatewayClientError.connectionClosed(code: closeCode.rawValue, reason: reason)
                    } else {
                        enrichedError = error
                    }
                    await handleDisconnection(error: enrichedError)
                }
                break
            }
        }
    }

    private func handleMessage(_ message: URLSessionWebSocketTask.Message) async {
        guard case .string(let text) = message else {
            print("[Gateway DEBUG] received non-string message")
            return
        }

        print("[Gateway DEBUG] received message: \(text.prefix(200))")

        guard let data = text.data(using: .utf8) else { return }

        // Try to decode as different message types
        do {
            let decoder = JSONDecoder()

            // First, check the type field
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let type = json["type"] as? String {

                switch type {
                case "event":
                    let event = try decoder.decode(GatewayEvent.self, from: data)
                    await handleEvent(event)

                case "res":
                    let response = try decoder.decode(GatewayResponse.self, from: data)
                    handleResponse(response)

                default:
                    print("[Gateway] Unknown message type: \(type)")
                }
            }
        } catch {
            print("[Gateway] Failed to decode message: \(error)")
        }
    }

    private func handleEvent(_ event: GatewayEvent) async {
        switch event.event {
        case "connect.challenge":
            handleChallenge(event.payload)

        case "pairing.approved":
            connectionState = .connected
            startPingLoop()

        case "pairing.rejected":
            lastError = "Pairing was rejected"
            disconnect()

        case "chat":
            // Gateway sends event "chat" with state in payload (delta, completed, etc.)
            if let state = event.payload?.dictionaryValue?["state"] as? String {
                onChatEvent?("chat.\(state)", event.payload)
            } else {
                onChatEvent?("chat", event.payload)
            }

        case let eventName where eventName.hasPrefix("chat."):
            onChatEvent?(eventName, event.payload)

        case "exec.approval.requested":
            if let payload = event.payload,
               let data = try? JSONSerialization.data(withJSONObject: payload.value),
               let request = try? JSONDecoder().decode(ExecApprovalRequest.self, from: data) {
                onExecApprovalRequested?(request)
            }

        case "log":
            if let payload = event.payload,
               let data = try? JSONSerialization.data(withJSONObject: payload.value),
               let entry = try? JSONDecoder().decode(LogEntry.self, from: data) {
                onLogEntry?(entry)
            }

        default:
            print("[Gateway] Unhandled event: \(event.event)")
        }
    }

    private func handleChallenge(_ payload: AnyCodable?) {
        guard let payload = payload,
              let dict = payload.dictionaryValue,
              let nonce = dict["nonce"] as? String else {
            lastError = "Invalid challenge payload"
            disconnect()
            return
        }

        // JSON integers decode as Int in AnyCodable — coerce to Int64
        let ts: Int64
        if let v = dict["ts"] as? Int64 {
            ts = v
        } else if let v = dict["ts"] as? Int {
            ts = Int64(v)
        } else if let v = dict["ts"] as? Double {
            ts = Int64(v)
        } else {
            lastError = "Invalid challenge payload (missing ts)"
            disconnect()
            return
        }

        currentChallenge = ConnectChallenge(nonce: nonce, ts: ts)
        // Fire-and-forget: must NOT await here because the receive loop
        // needs to keep running to process the connect response.
        Task { [weak self] in
            await self?.sendConnectRequest(nonce: nonce, timestamp: ts)
        }
    }

    private func sendConnectRequest(nonce: String, timestamp: Int64) async {
        guard let token = GatewayAuth.shared.gatewayToken else {
            lastError = "No token available"
            disconnect()
            return
        }

        connectionState = .authenticating
        
        #if DEBUG
        print("[Gateway DEBUG] token being sent: \(token.prefix(12))... (length: \(token.count))")
        #endif

        do {
            let params = ConnectParams(
                client: ClientInfo(),
                auth: AuthInfo(token: token),
                userAgent: "openclaw-ios/1.0.0",
                device: try DeviceIdentity.shared.createDeviceInfo(
                    nonce: nonce,
                    timestamp: timestamp,
                    token: token,
                    clientId: "openclaw-ios",
                    clientMode: "ui",
                    role: "operator",
                    scopes: ["operator.read", "operator.write", "operator.admin"]
                )
            )

            let response = try await request(method: "connect", params: params)
            print("[Gateway DEBUG] connect response: ok=\(response.ok) error=\(response.error?.message ?? "none")")

            if response.ok {
                // Check for device token in response
                if let payload = response.payload?.dictionaryValue,
                   let auth = payload["auth"] as? [String: Any],
                   let deviceToken = auth["deviceToken"] as? String {
                    GatewayAuth.shared.deviceToken = deviceToken
                }

                connectionState = .connected
                reconnectAttempts = 0
                startPingLoop()
            } else if let error = response.error {
                // Check if pairing is required (gateway sends code="NOT_PAIRED", requestId in details)
                if error.code == "NOT_PAIRED",
                   let details = (error.details ?? error.data)?.dictionaryValue,
                   let requestId = details["requestId"] as? String {
                    connectionState = .waitingForPairing(requestId: requestId)
                } else {
                    lastError = error.message ?? "Connection failed"
                    // On auth errors, don't auto-reconnect — user needs to fix credentials
                    if error.code == "UNAUTHORIZED" || error.code == "AUTH_FAILED" ||
                       (error.message?.lowercased().contains("unauthorized") == true) {
                        reconnectAttempts = maxReconnectAttempts // prevent auto-reconnect
                    }
                    disconnect()
                }
            }
        } catch {
            lastError = error.localizedDescription
            disconnect()
        }
    }

    private func handleResponse(_ response: GatewayResponse) {
        if let continuation = pendingRequests.removeValue(forKey: response.id) {
            continuation.resume(returning: response)
        }
    }

    private func handleDisconnection(error: Error) async {
        connectionState = .disconnected
        
        // Check if this was an auth error (from close reason or error type)
        let errorMsg = error.localizedDescription
        let isAuthError = errorMsg.lowercased().contains("unauthorized") ||
                          errorMsg.lowercased().contains("token_mismatch") ||
                          errorMsg.lowercased().contains("auth")
        
        lastError = errorMsg

        // Cancel any pending request continuations so they fail immediately
        // instead of timing out after 30s (e.g. when gateway closes socket mid-handshake)
        let pending = pendingRequests
        pendingRequests = [:]
        for (_, continuation) in pending {
            continuation.resume(throwing: error)
        }
        
        // Don't auto-reconnect on auth errors — user needs to fix credentials
        if isAuthError {
            reconnectAttempts = maxReconnectAttempts
        }

        // Auto-reconnect with exponential backoff
        if !isReconnecting && reconnectAttempts < maxReconnectAttempts {
            isReconnecting = true
            reconnectAttempts += 1

            let delay = min(pow(2.0, Double(reconnectAttempts)), 30.0)
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))

            isReconnecting = false
            await connect()
        }
    }

    // MARK: - Ping Loop

    private func startPingLoop() {
        pingTask?.cancel()
        pingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 15_000_000_000) // 15 seconds
                guard let self = self, self.connectionState.isConnected else { break }
                self.webSocketTask?.sendPing { error in
                    if error != nil {
                        Task { @MainActor in
                            await self.handleDisconnection(error: error!)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Request/Response

    func request<P: Encodable>(method: String, params: P) async throws -> GatewayResponse {
        let encoder = JSONEncoder()
        let paramsData = try encoder.encode(params)
        let paramsDict = try JSONSerialization.jsonObject(with: paramsData) as? [String: Any]

        return try await request(method: method, params: paramsDict)
    }

    func request(method: String, params: [String: Any]? = nil) async throws -> GatewayResponse {
        guard let task = webSocketTask else {
            throw GatewayClientError.notConnected
        }

        let request = GatewayRequest(method: method, params: params)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(request)
        guard let jsonString = String(data: data, encoding: .utf8) else {
            throw GatewayClientError.encodingFailed
        }
        
        #if DEBUG
        if method == "connect" {
            let debugJson = String(jsonString.prefix(3000))
            print("[Gateway DEBUG] connect request JSON: \(debugJson)")
            // Also write to file for easier debugging
            try? debugJson.write(toFile: "/tmp/openclaw-ios-connect.json", atomically: true, encoding: .utf8)
            NSLog("[Gateway DEBUG] connect request written to /tmp/openclaw-ios-connect.json")
        }
        #endif

        return try await withCheckedThrowingContinuation { continuation in
            pendingRequests[request.id] = continuation

            Task {
                do {
                    try await task.send(.string(jsonString))
                    print("[Gateway DEBUG] send completed for method=\(method) id=\(request.id.prefix(8))")
                } catch {
                    print("[Gateway DEBUG] send FAILED for method=\(method): \(error)")
                    if let cont = pendingRequests.removeValue(forKey: request.id) {
                        cont.resume(throwing: error)
                    }
                }
            }

            // Timeout after 30 seconds
            Task {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                if let cont = pendingRequests.removeValue(forKey: request.id) {
                    cont.resume(throwing: GatewayClientError.timeout)
                }
            }
        }
    }

    // MARK: - Convenience Methods

    func send(method: String) async throws -> GatewayResponse {
        return try await request(method: method, params: nil as [String: Any]?)
    }
}

// MARK: - Errors

enum GatewayClientError: Error, LocalizedError {
    case notConnected
    case encodingFailed
    case timeout
    case invalidResponse
    case connectionClosed(code: Int, reason: String)

    var errorDescription: String? {
        switch self {
        case .notConnected:
            return "Not connected to gateway"
        case .encodingFailed:
            return "Failed to encode request"
        case .timeout:
            return "Request timed out"
        case .invalidResponse:
            return "Invalid response from gateway"
        case .connectionClosed(_, let reason):
            return "Connection closed: \(reason)"
        }
    }
}
