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
        Group {
            if hasCodeBlocks {
                // Split into text/code block segments for proper rendering
                CodeAwareMessageView(content: content)
            } else {
                Text(renderedMarkdown)
                    .font(.body)
                    .textSelection(.enabled)
            }
        }
        .foregroundStyle(.primary)
        .padding(12)
        .background(backgroundColor)
        .cornerRadius(12)
    }

    private var backgroundColor: Color {
        switch role {
        case .user:       return .userBubble
        case .assistant, .system, .tool: return .assistantBubble
        }
    }

    private var hasCodeBlocks: Bool {
        content.contains("```")
    }

    private var renderedMarkdown: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace
        )
        return (try? AttributedString(markdown: content, options: options))
            ?? AttributedString(content)
    }
}

// MARK: - Code-Aware Message View

/// Renders a message that may contain fenced code blocks (``` ... ```).
/// Text segments use native markdown; code blocks get a monospace dark background.
struct CodeAwareMessageView: View {
    let content: String

    private var segments: [MessageSegment] {
        var result: [MessageSegment] = []
        var remaining = content

        while !remaining.isEmpty {
            if let startRange = remaining.range(of: "```") {
                // Text before the block
                let before = String(remaining[remaining.startIndex..<startRange.lowerBound])
                if !before.isEmpty {
                    result.append(.text(before))
                }
                remaining = String(remaining[startRange.upperBound...])

                // Consume optional language tag on same line
                if let newlineIdx = remaining.firstIndex(of: "\n") {
                    remaining = String(remaining[remaining.index(after: newlineIdx)...])
                }

                // Find closing ```
                if let endRange = remaining.range(of: "```") {
                    let code = String(remaining[remaining.startIndex..<endRange.lowerBound])
                        .trimmingCharacters(in: .init(charactersIn: "\n"))
                    result.append(.code(code))
                    remaining = String(remaining[endRange.upperBound...])
                    if remaining.hasPrefix("\n") {
                        remaining = String(remaining.dropFirst())
                    }
                } else {
                    // Unclosed block — treat as text
                    result.append(.text("```" + remaining))
                    remaining = ""
                }
            } else {
                result.append(.text(remaining))
                remaining = ""
            }
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(segments.indices, id: \.self) { i in
                switch segments[i] {
                case .text(let t):
                    if !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        let options = AttributedString.MarkdownParsingOptions(
                            interpretedSyntax: .inlineOnlyPreservingWhitespace
                        )
                        let rendered = (try? AttributedString(markdown: t, options: options))
                            ?? AttributedString(t)
                        Text(rendered)
                            .font(.body)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                case .code(let c):
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(c)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .padding(10)
                    }
                    .background(Color.black.opacity(0.35))
                    .cornerRadius(6)
                }
            }
        }
    }

    enum MessageSegment {
        case text(String)
        case code(String)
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
