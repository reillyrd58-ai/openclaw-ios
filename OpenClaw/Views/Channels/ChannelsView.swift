import SwiftUI

struct ChannelsView: View {
    @Environment(AppViewModel.self) private var appViewModel

    private var channelsViewModel: ChannelsViewModel {
        appViewModel.channelsViewModel
    }

    var body: some View {
        List {
            if channelsViewModel.channels.isEmpty {
                if channelsViewModel.isLoading {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                } else {
                    ContentUnavailableView(
                        "No Channels",
                        systemImage: "antenna.radiowaves.left.and.right",
                        description: Text("Configure channels in your gateway to see them here")
                    )
                }
            } else {
                ForEach(channelsViewModel.channels) { channel in
                    NavigationLink {
                        ChannelDetailView(channelId: channel.id)
                    } label: {
                        ChannelRow(channel: channel)
                    }
                }
            }
        }
        .navigationTitle("Channels")
        .refreshable {
            await channelsViewModel.refresh()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task {
                        await channelsViewModel.refresh()
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
    }
}

// MARK: - Channel Row

struct ChannelRow: View {
    let channel: Channel

    var body: some View {
        HStack(spacing: 12) {
            // Channel icon
            ZStack {
                Circle()
                    .fill(statusColor.opacity(0.2))
                    .frame(width: 40, height: 40)

                Image(systemName: channel.type.icon)
                    .foregroundStyle(statusColor)
            }

            // Channel info
            VStack(alignment: .leading, spacing: 4) {
                Text(channel.displayName)
                    .font(.body)
                    .fontWeight(.medium)

                Text(channel.type.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Status
            HStack(spacing: 6) {
                Image(systemName: channel.status.icon)
                    .font(.caption)
                    .foregroundStyle(statusColor)

                Text(channel.status.displayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var statusColor: Color {
        switch channel.status {
        case .connected:
            return .green
        case .disconnected:
            return .red
        case .reconnecting:
            return .orange
        case .error:
            return .red
        case .paused:
            return .yellow
        case .unknown:
            return .gray
        }
    }
}

#Preview {
    NavigationStack {
        ChannelsView()
    }
    .environment(AppViewModel())
}
