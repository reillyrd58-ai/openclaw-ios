import SwiftUI

struct SessionDetailView: View {
    let sessionKey: String
    @Environment(AppViewModel.self) private var appViewModel

    private var sessionsViewModel: SessionsViewModel {
        appViewModel.sessionsViewModel
    }

    /// Always reads the freshest version of this session from the view model.
    private var session: Session? {
        sessionsViewModel.session(for: sessionKey)
    }

    var body: some View {
        Group {
            if let session = session {
                sessionBody(session)
            } else {
                ContentUnavailableView(
                    "Session Not Found",
                    systemImage: "bubble.left.and.bubble.right"
                )
            }
        }
        .navigationTitle(session?.displayName ?? "Session")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func sessionBody(_ session: Session) -> some View {
        List {
            // Basic Info
            Section("Session Info") {
                LabeledContent("Key") {
                    Text(session.key)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                LabeledContent("Name", value: session.name.isEmpty ? "Unnamed" : session.name)

                if let channel = session.channel {
                    LabeledContent("Channel") {
                        HStack(spacing: 6) {
                            Image(systemName: session.channelIcon)
                                .foregroundStyle(.blue)
                                .font(.caption)
                            Text(channel.capitalized)
                        }
                    }
                }

                if let channelId = session.channelId {
                    LabeledContent("Channel ID") {
                        Text(channelId)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }

                LabeledContent("Messages", value: "\(session.messageCount)")
            }

            // Timestamps
            Section("Activity") {
                if let createdAt = session.createdAt {
                    LabeledContent("Created", value: createdAt.fullTimestampString)
                }
                LabeledContent("Last Activity", value: session.lastActivityString)
            }

            // Model & Settings
            Section("Settings") {
                if let model = session.model {
                    LabeledContent("Model") {
                        Text(model)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }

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

            // Actions
            Section {
                Button {
                    Task {
                        await appViewModel.chatViewModel.selectSession(session.key)
                        appViewModel.selectedTab = .chat
                    }
                } label: {
                    Label("Open in Chat", systemImage: "bubble.left.fill")
                }
                .foregroundStyle(.blue)
            }
        }
    }
}

#Preview {
    NavigationStack {
        SessionDetailView(sessionKey: "test-123")
    }
    .environment(AppViewModel())
}
