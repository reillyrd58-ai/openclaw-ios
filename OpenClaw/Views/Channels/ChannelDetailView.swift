import SwiftUI

struct ChannelDetailView: View {
    let channel: Channel

    var body: some View {
        List {
            // Status Section
            Section("Status") {
                HStack {
                    Image(systemName: channel.status.icon)
                        .foregroundStyle(statusColor)
                    Text(channel.status.displayName)
                        .foregroundStyle(statusColor)
                }

                if let error = channel.error {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Error")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(error)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.red)
                    }
                }

                if let connectedAt = channel.connectedAt {
                    LabeledContent("Connected Since", value: connectedAt.fullTimestampString)
                }
            }

            // Info Section
            Section("Channel Info") {
                LabeledContent("ID") {
                    Text(channel.id)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                LabeledContent("Type", value: channel.type.displayName)

                if !channel.name.isEmpty {
                    LabeledContent("Name", value: channel.name)
                }
            }

            // Config Section
            if let config = channel.config, !config.isEmpty {
                Section("Configuration") {
                    ForEach(Array(config.keys.sorted()), id: \.self) { key in
                        if let value = config[key] {
                            LabeledContent(key) {
                                Text(String(describing: value))
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                    }
                }
            }

            // QR Code Section (for WhatsApp/Telegram)
            if channel.type == .whatsapp || channel.type == .telegram {
                if channel.status == .disconnected {
                    Section("Login") {
                        VStack(spacing: 12) {
                            Image(systemName: "qrcode")
                                .font(.system(size: 48))
                                .foregroundStyle(.secondary)

                            Text("QR code login not yet implemented")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical)
                    }
                }
            }
        }
        .navigationTitle(channel.displayName)
        .navigationBarTitleDisplayMode(.inline)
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
        ChannelDetailView(channel: Channel(
            id: "whatsapp-1",
            type: .whatsapp,
            name: "Main WhatsApp",
            status: .connected,
            connectedAt: Date().addingTimeInterval(-3600),
            error: nil,
            config: ["phone": "+1234567890"]
        ))
    }
}
