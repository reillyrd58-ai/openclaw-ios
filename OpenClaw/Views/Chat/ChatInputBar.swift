import SwiftUI

struct ChatInputBar: View {
    @Binding var text: String
    let isStreaming: Bool
    let onSend: () -> Void
    let onAbort: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            // Text input
            TextField("Message", text: $text, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...6)
                .submitLabel(.send)
                .onSubmit {
                    // onSubmit fires on Return for single-line; for multiline
                    // it's only fired on hardware keyboards — treat as send
                    guard !isStreaming,
                          !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                    onSend()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.openClawSecondary)
                .cornerRadius(20)
                .focused($isFocused)
                .disabled(isStreaming)
                // ⌘↩ on hardware keyboard always sends
                .keyboardShortcut(.return, modifiers: .command)

            // Send/Abort button
            Button {
                if isStreaming {
                    onAbort()
                } else if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    onSend()
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(buttonColor)
                        .frame(width: 36, height: 36)

                    if isStreaming {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                }
            }
            .disabled(!isStreaming && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.openClawBackground)
    }

    private var buttonColor: Color {
        if isStreaming {
            return .red
        } else if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .gray.opacity(0.5)
        } else {
            return .blue
        }
    }
}

#Preview {
    VStack {
        Spacer()

        ChatInputBar(
            text: .constant(""),
            isStreaming: false,
            onSend: {},
            onAbort: {}
        )

        ChatInputBar(
            text: .constant("Hello, world!"),
            isStreaming: false,
            onSend: {},
            onAbort: {}
        )

        ChatInputBar(
            text: .constant(""),
            isStreaming: true,
            onSend: {},
            onAbort: {}
        )
    }
    .background(Color.openClawBackground)
}
