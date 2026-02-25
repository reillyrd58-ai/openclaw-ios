import SwiftUI

struct ToolCallCard: View {
    let toolCall: ToolCall
    @State private var isExpanded: Bool

    init(toolCall: ToolCall) {
        self.toolCall = toolCall
        self._isExpanded = State(initialValue: toolCall.isExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    // Status icon
                    statusIcon
                        .frame(width: 16, height: 16)

                    // Tool name
                    Text(toolCall.tool)
                        .font(.system(.caption, design: .monospaced))
                        .fontWeight(.medium)
                        .foregroundStyle(.primary)

                    Spacer()

                    // Expand/collapse
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .buttonStyle(.plain)

            // Content
            if isExpanded {
                Divider()
                    .padding(.horizontal, 12)

                VStack(alignment: .leading, spacing: 8) {
                    // Input (if present)
                    if let input = toolCall.input, !input.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Input")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)

                            ScrollView(.horizontal, showsIndicators: false) {
                                Text(input)
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    // Output
                    if !toolCall.output.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Output")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)

                            ScrollView {
                                Text(toolCall.output)
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(.primary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .textSelection(.enabled)
                            }
                            .frame(maxHeight: 200)
                        }
                    } else if toolCall.status == .running {
                        HStack(spacing: 8) {
                            ProgressView()
                                .scaleEffect(0.7)
                            Text("Running...")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(12)
            }
        }
        .background(Color.toolCallBackground)
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(borderColor, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch toolCall.status {
        case .pending:
            Image(systemName: "clock")
                .foregroundStyle(.secondary)
        case .running:
            ProgressView()
                .scaleEffect(0.6)
        case .completed:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .failed:
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(.red)
        }
    }

    private var borderColor: Color {
        switch toolCall.status {
        case .pending:
            return Color.secondary.opacity(0.3)
        case .running:
            return Color.blue.opacity(0.5)
        case .completed:
            return Color.green.opacity(0.3)
        case .failed:
            return Color.red.opacity(0.3)
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        ToolCallCard(toolCall: ToolCall(
            tool: "read_file",
            input: "{\"path\": \"/Users/example/file.txt\"}",
            output: "File contents go here...\nLine 2\nLine 3",
            status: .completed
        ))

        ToolCallCard(toolCall: ToolCall(
            tool: "execute_command",
            input: "{\"command\": \"ls -la\"}",
            output: "",
            status: .running
        ))

        ToolCallCard(toolCall: ToolCall(
            tool: "write_file",
            output: "Error: Permission denied",
            status: .failed
        ))
    }
    .padding()
    .background(Color.openClawBackground)
}
