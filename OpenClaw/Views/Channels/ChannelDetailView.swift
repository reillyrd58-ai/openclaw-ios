import SwiftUI
import CoreImage.CIFilterBuiltins

struct ChannelDetailView: View {
    let channelId: String
    @Environment(AppViewModel.self) private var appViewModel

    @State private var qrCodeData: String?
    @State private var isRequestingQR: Bool = false
    @State private var qrError: String?

    private let gateway = GatewayClient.shared

    /// Always reads the freshest version of this channel from the view model.
    private var channel: Channel? {
        appViewModel.channelsViewModel.channels.first { $0.id == channelId }
    }

    var body: some View {
        Group {
            if let channel = channel {
                channelBody(channel)
            } else {
                ContentUnavailableView("Channel Not Found", systemImage: "antenna.radiowaves.left.and.right")
            }
        }
        .navigationTitle(channel?.displayName ?? "Channel")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func channelBody(_ channel: Channel) -> some View {
        List {
            // Status Section
            Section("Status") {
                HStack {
                    Image(systemName: channel.status.icon)
                        .foregroundStyle(statusColor(for: channel))
                    Text(channel.status.displayName)
                        .foregroundStyle(statusColor(for: channel))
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

            // QR Code / Login Section (WhatsApp, Telegram)
            if channel.needsQRLogin {
                Section("Login") {
                    if let qrData = qrCodeData {
                        VStack(spacing: 16) {
                            if let qrImage = generateQRCode(from: qrData) {
                                Image(uiImage: qrImage)
                                    .interpolation(.none)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 220, height: 220)
                                    .padding(12)
                                    .background(Color.white)
                                    .cornerRadius(12)
                            } else {
                                // Fallback: show raw QR string (some channels return text)
                                Text(qrData)
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            }

                            Text("Scan this QR code in the \(channel.type.displayName) app")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)

                            Button("Refresh QR Code") {
                                Task { await requestQRCode() }
                            }
                            .font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical)

                    } else if let error = qrError {
                        VStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            Button("Try Again") {
                                Task { await requestQRCode() }
                            }
                            .font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical)

                    } else {
                        Button {
                            Task { await requestQRCode() }
                        } label: {
                            if isRequestingQR {
                                HStack {
                                    ProgressView().scaleEffect(0.8)
                                    Text("Requesting QR code…")
                                }
                            } else {
                                Label("Generate Login QR Code", systemImage: "qrcode")
                            }
                        }
                        .disabled(isRequestingQR)
                    }
                }
            }
        }
    }

    // MARK: - QR Login

    private func requestQRCode() async {
        isRequestingQR = true
        qrError = nil
        qrCodeData = nil

        do {
            let params: [String: Any] = ["channel": channelId]
            let response = try await gateway.request(method: "web.login.qr", params: params)

            if response.ok, let payload = response.payload {
                // Gateway may return qr field (string), or url, or data
                let dict = payload.dictionaryValue
                if let qr = dict?["qr"] as? String {
                    qrCodeData = qr
                } else if let url = dict?["url"] as? String {
                    qrCodeData = url
                } else if let data = dict?["data"] as? String {
                    qrCodeData = data
                } else {
                    qrError = "Gateway returned unexpected QR format"
                }
            } else {
                qrError = response.error?.message ?? "Failed to request QR code"
            }
        } catch {
            qrError = error.localizedDescription
        }

        isRequestingQR = false
    }

    private func generateQRCode(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let outputImage = filter.outputImage else { return nil }
        // Scale up 10x for crisp display
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    // MARK: - Helpers

    private func statusColor(for channel: Channel) -> Color {
        switch channel.status {
        case .connected:    return .green
        case .disconnected: return .red
        case .reconnecting: return .orange
        case .error:        return .red
        case .paused:       return .yellow
        case .unknown:      return .gray
        }
    }
}

#Preview {
    NavigationStack {
        ChannelDetailView(channelId: "whatsapp-1")
    }
    .environment(AppViewModel())
}
