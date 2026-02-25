import SwiftUI

struct NodesView: View {
    @Environment(AppViewModel.self) private var appViewModel

    private var settingsVM: SettingsViewModel {
        appViewModel.settingsViewModel
    }

    var body: some View {
        List {
            if settingsVM.nodes.isEmpty {
                if settingsVM.isLoading {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                } else {
                    ContentUnavailableView(
                        "No Nodes",
                        systemImage: "server.rack",
                        description: Text("Paired nodes will appear here when connected")
                    )
                }
            } else {
                ForEach(settingsVM.nodes) { node in
                    NodeRow(node: node)
                }
            }
        }
        .navigationTitle("Nodes")
        .navigationBarTitleDisplayMode(.large)
        .refreshable {
            await settingsVM.loadNodes()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await settingsVM.loadNodes() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .task {
            await settingsVM.loadNodes()
        }
    }
}

// MARK: - Node Row

struct NodeRow: View {
    let node: Node

    var body: some View {
        HStack(spacing: 12) {
            // Platform icon with status ring
            ZStack(alignment: .bottomTrailing) {
                ZStack {
                    Circle()
                        .fill(Color.secondary.opacity(0.12))
                        .frame(width: 44, height: 44)

                    Image(systemName: node.platformIcon)
                        .font(.system(size: 20))
                        .foregroundStyle(.primary)
                }

                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
                    .overlay(
                        Circle()
                            .stroke(Color.openClawBackground, lineWidth: 2)
                    )
                    .offset(x: 2, y: 2)
            }

            // Info
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(node.displayName)
                        .font(.body)
                        .fontWeight(.medium)

                    Text(node.status.displayName)
                        .font(.caption2)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(statusColor.opacity(0.15))
                        .foregroundStyle(statusColor)
                        .cornerRadius(4)
                }

                HStack(spacing: 12) {
                    if let platform = node.platform {
                        Label(platform, systemImage: "cpu")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if let version = node.version {
                        Label(version, systemImage: "tag")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Text("Last seen \(node.lastSeenString)")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }

            Spacer()

            // Node ID
            Text(node.id.prefix(8).description)
                .font(.system(.caption2, design: .monospaced))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }

    private var statusColor: Color {
        switch node.status {
        case .online:  return .green
        case .offline: return .red
        case .unknown: return .gray
        }
    }
}

#Preview {
    NavigationStack {
        NodesView()
    }
    .environment(AppViewModel())
}
