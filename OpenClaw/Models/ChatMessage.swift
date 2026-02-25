import Foundation

// MARK: - Chat Message

struct ChatMessage: Identifiable, Equatable {
    let id: String
    let role: MessageRole
    var content: String
    let timestamp: Date
    var toolCalls: [ToolCall]
    var thinking: String?
    var isStreaming: Bool

    init(
        id: String = UUID().uuidString,
        role: MessageRole,
        content: String,
        timestamp: Date = Date(),
        toolCalls: [ToolCall] = [],
        thinking: String? = nil,
        isStreaming: Bool = false
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.timestamp = timestamp
        self.toolCalls = toolCalls
        self.thinking = thinking
        self.isStreaming = isStreaming
    }

    static func == (lhs: ChatMessage, rhs: ChatMessage) -> Bool {
        lhs.id == rhs.id &&
        lhs.role == rhs.role &&
        lhs.content == rhs.content &&
        lhs.toolCalls == rhs.toolCalls &&
        lhs.thinking == rhs.thinking &&
        lhs.isStreaming == rhs.isStreaming
    }
}

// MARK: - Message Role

enum MessageRole: String, Codable, Equatable {
    case user
    case assistant
    case system
    case tool

    var displayName: String {
        switch self {
        case .user:
            return "You"
        case .assistant:
            return "Assistant"
        case .system:
            return "System"
        case .tool:
            return "Tool"
        }
    }
}

// MARK: - Tool Call

struct ToolCall: Identifiable, Equatable {
    let id: String
    let tool: String
    var input: String?
    var output: String
    var status: ToolCallStatus
    var isExpanded: Bool

    init(
        id: String = UUID().uuidString,
        tool: String,
        input: String? = nil,
        output: String = "",
        status: ToolCallStatus = .running,
        isExpanded: Bool = true
    ) {
        self.id = id
        self.tool = tool
        self.input = input
        self.output = output
        self.status = status
        self.isExpanded = isExpanded
    }

    static func == (lhs: ToolCall, rhs: ToolCall) -> Bool {
        lhs.id == rhs.id &&
        lhs.tool == rhs.tool &&
        lhs.input == rhs.input &&
        lhs.output == rhs.output &&
        lhs.status == rhs.status
    }
}

// MARK: - Tool Call Status

enum ToolCallStatus: Equatable {
    case pending
    case running
    case completed
    case failed

    var icon: String {
        switch self {
        case .pending:
            return "clock"
        case .running:
            return "arrow.triangle.2.circlepath"
        case .completed:
            return "checkmark.circle.fill"
        case .failed:
            return "xmark.circle.fill"
        }
    }
}

// MARK: - Chat History Response Conversion

extension ChatMessage {
    static func from(data: ChatMessageData) -> ChatMessage {
        let role = MessageRole(rawValue: data.role) ?? .assistant
        let timestamp = data.timestamp.map { Date(timeIntervalSince1970: Double($0) / 1000) } ?? Date()

        let toolCalls = data.toolCalls?.map { toolData -> ToolCall in
            ToolCall(
                id: toolData.toolCallId,
                tool: toolData.tool,
                input: toolData.input?.stringValue,
                output: toolData.output ?? "",
                status: toolData.status == "completed" ? .completed : .failed,
                isExpanded: false
            )
        } ?? []

        return ChatMessage(
            id: data.messageId,
            role: role,
            content: data.content ?? "",
            timestamp: timestamp,
            toolCalls: toolCalls,
            thinking: data.thinking,
            isStreaming: false
        )
    }
}
