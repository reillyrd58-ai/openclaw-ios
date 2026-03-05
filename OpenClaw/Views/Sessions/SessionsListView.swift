import SwiftUI

struct SessionsListView: View {
    @Environment(AppViewModel.self) private var appViewModel
    @Environment(SubscriptionManager.self) private var subscriptionManager

    @State private var showPaywall: Bool = false

    private var sessionsViewModel: SessionsViewModel {
        appViewModel.sessionsViewModel
    }

    private var chatViewModel: ChatViewModel {
        appViewModel.chatViewModel
    }

    var body: some View {
        List {
            if sessionsViewModel.sessions.isEmpty {
                if sessionsViewModel.isLoading {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                } else {
                    ContentUnavailableView(
                        "No Sessions",
                        systemImage: "bubble.left.and.bubble.right",
                        description: Text("Chat sessions will appear here")
                    )
                }
            } else {
                ForEach(sessionsViewModel.sessions) { session in
                    sessionRow(for: session)
                }
            }
        }
        .navigationTitle("Sessions")
        .refreshable {
            await sessionsViewModel.loadSessions()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task {
                        await sessionsViewModel.loadSessions()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
    }

    @ViewBuilder
    private func sessionRow(for session: Session) -> some View {
        if subscriptionManager.hasProAccess {
            NavigationLink {
                SessionDetailView(sessionKey: session.key)
            } label: {
                SessionRow(session: session, isSelected: session.key == chatViewModel.selectedSessionKey)
            }
            .swipeActions(edge: .trailing) {
                Button {
                    Task {
                        await chatViewModel.selectSession(session.key)
                        appViewModel.selectedTab = .chat
                    }
                } label: {
                    Label("Open", systemImage: "bubble.left")
                }
                .tint(.blue)
            }
        } else {
            Button {
                showPaywall = true
            } label: {
                HStack {
                    SessionRow(session: session, isSelected: session.key == chatViewModel.selectedSessionKey)
                    Spacer()
                    Image(systemName: "crown.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                }
            }
            .buttonStyle(.plain)
            .swipeActions(edge: .trailing) {
                Button {
                    Task {
                        await chatViewModel.selectSession(session.key)
                        appViewModel.selectedTab = .chat
                    }
                } label: {
                    Label("Open", systemImage: "bubble.left")
                }
                .tint(.blue)
            }
        }
    }
}

// MARK: - Session Row

struct SessionRow: View {
    let session: Session
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            // Channel icon
            ZStack {
                Circle()
                    .fill(Color.blue.opacity(0.2))
                    .frame(width: 40, height: 40)

                Image(systemName: session.channelIcon)
                    .foregroundStyle(.blue)
            }

            // Session info
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(session.displayName)
                        .font(.body)
                        .fontWeight(.medium)
                        .lineLimit(1)

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }

                HStack(spacing: 8) {
                    if let channel = session.channel {
                        Text(channel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text("\(session.messageCount) messages")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            // Last activity
            VStack(alignment: .trailing, spacing: 4) {
                Text(session.lastActivityString)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 4) {
                    if session.thinking {
                        Image(systemName: "brain")
                            .font(.caption2)
                            .foregroundStyle(.purple)
                    }
                    if session.verbose {
                        Image(systemName: "text.alignleft")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    NavigationStack {
        SessionsListView()
    }
    .environment(AppViewModel())
}
