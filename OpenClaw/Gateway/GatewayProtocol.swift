import Foundation

// MARK: - Base Message Types

/// Outgoing request message
struct GatewayRequest: Encodable {
    let type = "req"
    let id: String
    let method: String
    let params: [String: AnyCodable]?

    init(method: String, params: [String: Any]? = nil) {
        self.id = UUID().uuidString
        self.method = method
        self.params = params?.mapValues { AnyCodable($0) }
    }
}

/// Incoming response message
struct GatewayResponse: Decodable, Sendable {
    let type: String
    let id: String
    let ok: Bool
    let payload: AnyCodable?
    let error: GatewayError?
}

/// Incoming event message
struct GatewayEvent: Decodable {
    let type: String
    let event: String
    let payload: AnyCodable?
    let seq: Int?
}

/// Gateway error structure
struct GatewayError: Decodable, Error, LocalizedError, Sendable {
    let code: String?
    let message: String?
    let data: AnyCodable?
    let details: AnyCodable?  // gateway uses "details" (errorShape spread), not "data"

    var errorDescription: String? {
        message ?? code ?? "Unknown gateway error"
    }
}

// MARK: - Connect Flow

struct ConnectChallenge: Decodable {
    let nonce: String
    let ts: Int64
}

struct ConnectParams: Encodable {
    let minProtocol: Int = 3
    let maxProtocol: Int = 3
    let client: ClientInfo
    let role: String = "operator"
    let scopes: [String] = ["operator.read", "operator.write", "operator.admin"]
    let caps: [String] = []
    let commands: [String] = []
    let permissions: [String: Bool] = [:]
    let auth: AuthInfo
    let locale: String = "en-US"
    let userAgent: String
    let device: DeviceInfo
}

struct ClientInfo: Encodable {
    let id: String = "openclaw-ios"
    let version: String = "1.0.0"
    let platform: String = "ios"
    let mode: String = "ui"
}

struct AuthInfo: Encodable {
    let token: String
}

struct DeviceInfo: Encodable {
    let id: String
    let publicKey: String
    let signature: String
    let signedAt: Int64
    let nonce: String
}

struct HelloOkPayload: Decodable {
    let type: String
    let `protocol`: Int?
    let policy: Policy?
    let auth: AuthResponse?

    struct Policy: Decodable {
        let tickIntervalMs: Int?
    }

    struct AuthResponse: Decodable {
        let deviceToken: String?
    }
}

// MARK: - Chat Messages

struct ChatHistoryParams: Encodable {
    let sessionKey: String
    let limit: Int?
    let before: String?
}

struct ChatSendParams: Encodable {
    let sessionKey: String
    let message: String
    let idempotencyKey: String
}

struct ChatSendResponse: Decodable {
    let runId: String
    let status: String
}

struct ChatAbortParams: Encodable {
    let sessionKey: String
}

// MARK: - Sessions

struct SessionListResponse: Decodable {
    let sessions: [SessionData]
}

struct SessionData: Decodable, Identifiable {
    let key: String
    let name: String?
    let channel: String?
    let channelId: String?
    let createdAt: Int64?
    let lastActivityAt: Int64?
    let messageCount: Int?
    let model: String?
    let thinking: Bool?
    let verbose: Bool?

    var id: String { key }
}

struct SessionPatchParams: Encodable {
    let sessionKey: String
    let thinking: Bool?
    let verbose: Bool?
}

// MARK: - Channels

struct ChannelStatusResponse: Decodable {
    let channels: [ChannelData]
}

struct ChannelData: Decodable, Identifiable {
    let id: String
    let type: String
    let name: String?
    let status: String
    let connectedAt: Int64?
    let error: String?
    let config: AnyCodable?
}

// MARK: - Cron

struct CronListResponse: Decodable {
    let jobs: [CronJobData]
}

struct CronJobData: Decodable, Identifiable {
    let id: String
    let name: String
    let schedule: String
    let enabled: Bool
    let command: String?
    let lastRunAt: Int64?
    let lastRunStatus: String?
    let nextRunAt: Int64?
}

struct CronAddParams: Encodable {
    let name: String
    let schedule: String
    let command: String
    let enabled: Bool
}

struct CronUpdateParams: Encodable {
    let id: String
    let name: String?
    let schedule: String?
    let command: String?
    let enabled: Bool?
}

// MARK: - Skills

struct SkillsListResponse: Decodable {
    let skills: [SkillData]
}

struct SkillData: Decodable, Identifiable {
    let id: String
    let name: String
    let description: String?
    let enabled: Bool
    let version: String?
}

// MARK: - Nodes

struct NodeListResponse: Decodable {
    let nodes: [NodeData]
}

struct NodeData: Decodable, Identifiable {
    let id: String
    let name: String?
    let status: String
    let connectedAt: Int64?
    let lastSeenAt: Int64?
    let platform: String?
    let version: String?
}

// MARK: - System

struct SystemStatusResponse: Decodable {
    let version: String?
    let uptime: Double?
    let startedAt: Int64?
    let status: String?
}

struct SystemPresenceResponse: Decodable {
    let instances: [PresenceInstance]
}

struct PresenceInstance: Decodable, Identifiable {
    let host: String?
    let ip: String?
    let version: String?
    let platform: String?
    let deviceFamily: String?
    let mode: String?
    let role: String?
    let connectedAt: Int64?

    var id: String {
        // Gateway doesn't send an id; synthesize from host+ip
        "\(host ?? "unknown")-\(ip ?? UUID().uuidString)"
    }

    enum CodingKeys: String, CodingKey {
        case host, ip, version, platform, deviceFamily, mode, role, connectedAt
    }
}

struct ModelsListResponse: Decodable {
    let models: [ModelInfo]
}

struct ModelInfo: Decodable, Identifiable {
    let id: String
    let name: String?
    let provider: String?
    let available: Bool?
}

// MARK: - Config

struct ConfigGetResponse: Decodable {
    let value: AnyCodable?
}

struct ConfigSetParams: Encodable {
    let path: String
    let value: AnyCodable
}

// MARK: - Logs

struct LogEntry: Decodable, Identifiable {
    let id: String?
    let timestamp: Int64?
    let level: String?
    let message: String?
    let source: String?
    let data: AnyCodable?

    var entryId: String {
        id ?? UUID().uuidString
    }
}

// MARK: - Exec Approvals

struct ExecApprovalRequest: Decodable, Identifiable {
    let id: String
    let sessionKey: String?
    let tool: String?
    let command: String?
    let description: String?
    let requestedAt: Int64?
}

struct ExecApprovalResolveParams: Encodable {
    let id: String
    let approved: Bool
    let reason: String?
}

// MARK: - Chat Events

enum ChatEventType: String {
    case started = "chat.started"
    case delta = "chat.delta"
    case toolStart = "chat.tool.start"
    case toolOutput = "chat.tool.output"
    case toolEnd = "chat.tool.end"
    case thinking = "chat.thinking"
    case completed = "chat.completed"
    case final_ = "chat.final"
    case error = "chat.error"
    case aborted = "chat.aborted"
}

struct ChatDeltaPayload: Decodable {
    let runId: String?
    let sessionKey: String?
    let content: String?
    let role: String?
}

struct ChatToolStartPayload: Decodable {
    let runId: String?
    let sessionKey: String?
    let toolId: String?
    let tool: String?
    let input: AnyCodable?
}

struct ChatToolOutputPayload: Decodable {
    let runId: String?
    let sessionKey: String?
    let toolId: String?
    let output: String?
}

struct ChatToolEndPayload: Decodable {
    let runId: String?
    let sessionKey: String?
    let toolId: String?
    let result: AnyCodable?
}

struct ChatThinkingPayload: Decodable {
    let runId: String?
    let sessionKey: String?
    let content: String?
}

struct ChatCompletedPayload: Decodable {
    let runId: String?
    let sessionKey: String?
    let message: ChatMessageData?
}

struct ChatMessageData: Decodable, Identifiable {
    let id: String?
    let role: String
    let rawContent: AnyCodable?
    let timestamp: Int64?
    let toolCalls: [ToolCallData]?
    let thinking: String?
    let stopReason: String?

    var messageId: String {
        id ?? UUID().uuidString
    }

    /// Extract text content from either a plain string or Anthropic content blocks array
    var content: String? {
        guard let raw = rawContent else { return nil }
        // Plain string
        if let str = raw.stringValue {
            return str
        }
        // Array of content blocks: [{"type":"text","text":"..."}, ...]
        if let blocks = raw.arrayValue {
            let texts: [String] = blocks.compactMap { block in
                if let dict = block as? [String: Any],
                   let type = dict["type"] as? String, type == "text",
                   let text = dict["text"] as? String {
                    return text
                }
                return nil
            }
            return texts.joined(separator: "\n")
        }
        return nil
    }

    enum CodingKeys: String, CodingKey {
        case id, role, timestamp, toolCalls, thinking, stopReason
        case rawContent = "content"
    }
}

struct ToolCallData: Decodable, Identifiable {
    let id: String?
    let tool: String
    let input: AnyCodable?
    let output: String?
    let status: String?

    var toolCallId: String {
        id ?? UUID().uuidString
    }
}

// MARK: - AnyCodable Helper

struct AnyCodable: Codable, @unchecked Sendable {
    let value: Any

    init(_ value: Any) {
        self.value = value
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if container.decodeNil() {
            self.value = NSNull()
        } else if let bool = try? container.decode(Bool.self) {
            self.value = bool
        } else if let int = try? container.decode(Int.self) {
            self.value = int
        } else if let double = try? container.decode(Double.self) {
            self.value = double
        } else if let string = try? container.decode(String.self) {
            self.value = string
        } else if let array = try? container.decode([AnyCodable].self) {
            self.value = array.map { $0.value }
        } else if let dictionary = try? container.decode([String: AnyCodable].self) {
            self.value = dictionary.mapValues { $0.value }
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Cannot decode AnyCodable")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()

        switch value {
        case is NSNull:
            try container.encodeNil()
        case let bool as Bool:
            try container.encode(bool)
        case let int as Int:
            try container.encode(int)
        case let double as Double:
            try container.encode(double)
        case let string as String:
            try container.encode(string)
        case let array as [Any]:
            try container.encode(array.map { AnyCodable($0) })
        case let dictionary as [String: Any]:
            try container.encode(dictionary.mapValues { AnyCodable($0) })
        default:
            throw EncodingError.invalidValue(value, EncodingError.Context(codingPath: encoder.codingPath, debugDescription: "Cannot encode AnyCodable"))
        }
    }

    var stringValue: String? {
        value as? String
    }

    var intValue: Int? {
        value as? Int
    }

    var boolValue: Bool? {
        value as? Bool
    }

    var dictionaryValue: [String: Any]? {
        value as? [String: Any]
    }

    var arrayValue: [Any]? {
        value as? [Any]
    }
}
