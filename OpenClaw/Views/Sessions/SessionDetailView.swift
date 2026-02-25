import SwiftUI

struct SessionDetailView: View {
    let session: Session
    @Environment(AppViewModel.self) private var appViewModel

    private var sessionsViewModel: SessionsViewModel {
        appViewModel.sessionsViewModel
    }

    var body: some View {
        List {
            // Basic Info
            Section("Session Info") {
                LabeledContent("Key") {
                    Text(session.key)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                LabeledContent("Name", value: session.name.isEmpty ? "Unnamed" : session.name)

                if let channel = session.channel {
                    LabeledContent("Channel", value: channel)
                }

                if let channelId = session.channelId {
                    LabeledContent("Channel ID") {
                        Text(channelId)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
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

            // Model Settings
            Section("Settings") {
                if let model = session.model {
                    LabeledContent("Model", value: model)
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
                    Label("Open Chat", systemImage: "bubble.left.fill")
                }
            }
        }
        .navigationTitle(session.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        SessionDetailView(session: Session(
            id: "test-123",
            key: "test-123",
            name: "Test Session",
            channel: "whatsapp",
            channelId: "+1234567890",
            createdAt: Date().addingTimeInterval(-86400),
            lastActivityAt: Date().addingTimeInterval(-3600),
            messageCount: 42,
            model: "claude-3-opus",
            thinking: true,
            verbose: false
        ))
    }
    .environment(AppViewModel())
}
