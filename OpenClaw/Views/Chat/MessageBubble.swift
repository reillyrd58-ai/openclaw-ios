import SwiftUI

struct MessageBubble: View {
    let message: ChatMessage
    @State private var showThinking = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if message.role == .user {
                Spacer(minLength: 40)
            }

            VStack(alignment: message.role == .user ? .trailing : .leading, spacing: 8) {
                // Role header
                HStack(spacing: 4) {
                    if message.role != .user {
                        Image(systemName: roleIcon)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    Text(message.role.displayName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    Text(message.timestamp.timestampString)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)

                    if message.isStreaming {
                        ProgressView()
                            .scaleEffect(0.5)
                    }
                }

                // Thinking block (if present)
                if let thinking = message.thinking, !thinking.isEmpty {
                    ThinkingBlock(content: thinking, isExpanded: $showThinking)
                }

                // Tool calls
                ForEach(message.toolCalls) { toolCall in
                    ToolCallCard(toolCall: toolCall)
                }

                // Content
                if !message.content.isEmpty {
                    MessageContent(content: message.content, role: message.role)
                }
            }

            if message.role != .user {
                Spacer(minLength: 40)
            }
        }
    }

    private var roleIcon: String {
        switch message.role {
        case .assistant:
            return "sparkles"
        case .system:
            return "gear"
        case .tool:
            return "wrench"
        case .user:
            return "person"
        }
    }
}

// MARK: - Message Content

struct MessageContent: View {
    let content: String
    let role: MessageRole

    var body: some View {
        Text(attributedContent)
            .font(.body)
            .foregroundStyle(.primary)
            .padding(12)
            .background(backgroundColor)
            .cornerRadius(12)
            .textSelection(.enabled)
    }

    private var backgroundColor: Color {
        switch role {
        case .user:
            return .userBubble
        case .assistant, .system, .tool:
            return .assistantBubble
        }
    }

    private var attributedContent: AttributedString {
        // Basic markdown-like formatting
        var result = AttributedString(content)

        // Code blocks (```...```)
        if let codeBlockRegex = try? Regex("```[\\s\\S]*?```") {
            for match in content.matches(of: codeBlockRegex) {
                if let range = result.range(of: String(content[match.range])) {
                    result[range].font = .system(.body, design: .monospaced)
                    result[range].backgroundColor = Color.black.opacity(0.3)
                }
            }
        }

        // Inline code (`...`)
        if let inlineCodeRegex = try? Regex("`[^`]+`") {
            for match in content.matches(of: inlineCodeRegex) {
                if let range = result.range(of: String(content[match.range])) {
                    result[range].font = .system(.caption, design: .monospaced)
                    result[range].backgroundColor = Color.black.opacity(0.2)
                }
            }
        }

        // Bold (**...**)
        if let boldRegex = try? Regex("\\*\\*[^*]+\\*\\*") {
            for match in content.matches(of: boldRegex) {
                if let range = result.range(of: String(content[match.range])) {
                    result[range].font = .body.bold()
                }
            }
        }

        return result
    }
}

// MARK: - Thinking Block

struct ThinkingBlock: View {
    let content: String
    @Binding var isExpanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation {
                    isExpanded.toggle()
                }
            } label: {
                HStack {
                    Image(systemName: "brain")
                        .foregroundStyle(.purple)
                    Text("Thinking")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                Text(content)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(8)
                    .background(Color.purple.opacity(0.1))
                    .cornerRadius(6)
            }
        }
        .padding(12)
        .background(Color.openClawTertiary)
        .cornerRadius(8)
    }
}

#Preview {
    VStack(spacing: 16) {
        MessageBubble(message: ChatMessage(
            role: .user,
            content: "Hello, can you help me with something?"
        ))

        MessageBubble(message: ChatMessage(
            role: .assistant,
            content: "Of course! I'd be happy to help. What do you need assistance with?\n\nHere's some **bold** text and `inline code`.",
            toolCalls: [
                ToolCall(tool: "read_file", output: "File contents here...", status: .completed)
            ],
            thinking: "Let me think about this carefully..."
        ))
    }
    .padding()
    .background(Color.openClawBackground)
}
