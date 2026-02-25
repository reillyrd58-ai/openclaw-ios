import SwiftUI

struct ChatView: View {
    @Environment(AppViewModel.self) private var appViewModel
    @State private var showSessionPicker = false

    private var chatViewModel: ChatViewModel {
        appViewModel.chatViewModel
    }

    private var sessionsViewModel: SessionsViewModel {
        appViewModel.sessionsViewModel
    }

    var body: some View {
        VStack(spacing: 0) {
            // Messages
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(chatViewModel.messages) { message in
                            MessageBubble(message: message)
                                .id(message.id)
                        }

                        // Error banner
                        if let error = chatViewModel.error {
                            ErrorBanner(message: error) {
                                chatViewModel.error = nil
                            }
                        }
                    }
                    .padding()
                }
                .onChange(of: chatViewModel.messages.count) { _, _ in
                    if let lastMessage = chatViewModel.messages.last {
                        withAnimation {
                            proxy.scrollTo(lastMessage.id, anchor: .bottom)
                        }
                    }
                }
            }

            Divider()

            // Input bar
            ChatInputBar(
                text: Binding(
                    get: { chatViewModel.inputText },
                    set: { chatViewModel.inputText = $0 }
                ),
                isStreaming: chatViewModel.isStreaming,
                onSend: {
                    Task {
                        await chatViewModel.sendMessage()
                    }
                },
                onAbort: {
                    Task {
                        await chatViewModel.abortStream()
                    }
                }
            )
        }
        .navigationTitle(currentSessionName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button {
                    showSessionPicker = true
                } label: {
                    HStack(spacing: 4) {
                        Text(currentSessionName)
                            .fontWeight(.semibold)
                        Image(systemName: "chevron.down")
                            .font(.caption)
                    }
                }
                .foregroundStyle(.primary)
            }

            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        Task {
                            await chatViewModel.loadHistory()
                        }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }

                    if let sessionKey = chatViewModel.selectedSessionKey,
                       let session = sessionsViewModel.session(for: sessionKey) {
                        Divider()

                        Toggle("Thinking Mode", isOn: Binding(
                            get: { session.thinking },
                            set: { newValue in
                                Task {
                                    await sessionsViewModel.patchSession(session, thinking: newValue, verbose: nil)
                                }
                            }
                        ))

                        Toggle("Verbose Mode", isOn: Binding(
                            get: { session.verbose },
                            set: { newValue in
                                Task {
                                    await sessionsViewModel.patchSession(session, thinking: nil, verbose: newValue)
                                }
                            }
                        ))
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .sheet(isPresented: $showSessionPicker) {
            SessionPickerSheet(
                sessions: sessionsViewModel.sessions,
                selectedKey: chatViewModel.selectedSessionKey
            ) { sessionKey in
                Task {
                    await chatViewModel.selectSession(sessionKey)
                }
                showSessionPicker = false
            }
        }
    }

    private var currentSessionName: String {
        if let key = chatViewModel.selectedSessionKey,
           let session = sessionsViewModel.session(for: key) {
            return session.displayName
        }
        return "Chat"
    }
}

// MARK: - Session Picker Sheet

struct SessionPickerSheet: View {
    let sessions: [Session]
    let selectedKey: String?
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(sessions) { session in
                    Button {
                        onSelect(session.key)
                    } label: {
                        HStack {
                            Image(systemName: session.channelIcon)
                                .foregroundStyle(.blue)
                                .frame(width: 24)

                            VStack(alignment: .leading) {
                                Text(session.displayName)
                                    .foregroundStyle(.primary)
                                Text("\(session.messageCount) messages")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if session.key == selectedKey {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.blue)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Select Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Error Banner

struct ErrorBanner: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)

            Text(message)
                .font(.caption)
                .foregroundStyle(.primary)

            Spacer()

            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(Color.red.opacity(0.15))
        .cornerRadius(8)
    }
}

#Preview {
    NavigationStack {
        ChatView()
    }
    .environment(AppViewModel())
}
