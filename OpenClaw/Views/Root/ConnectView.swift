import SwiftUI

struct ConnectView: View {
    @Environment(AppViewModel.self) private var appViewModel
    @State private var gatewayURL: String = ""
    @State private var gatewayToken: String = ""
    @State private var showToken: Bool = false
    @State private var isConnecting: Bool = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 32) {
                    // Header
                    VStack(spacing: 12) {
                        Image(systemName: "network")
                            .font(.system(size: 64))
                            .foregroundStyle(.blue)

                        Text("Connect to Gateway")
                            .font(.title)
                            .fontWeight(.bold)

                        Text("Enter your OpenClaw gateway URL and authentication token to connect.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 40)

                    // Form
                    VStack(spacing: 20) {
                        // Gateway URL
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Gateway URL")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundStyle(.secondary)

                            TextField("ws://192.168.1.x:18789", text: $gatewayURL)
                                .textFieldStyle(.roundedBorder)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                        }

                        // Gateway Token
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Authentication Token")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundStyle(.secondary)

                            HStack {
                                if showToken {
                                    TextField("Token", text: $gatewayToken)
                                        .textFieldStyle(.roundedBorder)
                                        .textInputAutocapitalization(.never)
                                        .autocorrectionDisabled()
                                } else {
                                    SecureField("Token", text: $gatewayToken)
                                        .textFieldStyle(.roundedBorder)
                                }

                                Button {
                                    showToken.toggle()
                                } label: {
                                    Image(systemName: showToken ? "eye.slash" : "eye")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        // Error
                        if let error = error {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.red)
                                Text(error)
                                    .foregroundStyle(.red)
                            }
                            .font(.caption)
                        }

                        // Connect Button
                        Button {
                            connect()
                        } label: {
                            HStack {
                                if isConnecting {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Image(systemName: "bolt.fill")
                                }
                                Text("Connect")
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!isValid || isConnecting)
                    }
                    .padding(.horizontal)

                    // Help text
                    VStack(spacing: 8) {
                        Text("Need help?")
                            .font(.subheadline)
                            .fontWeight(.medium)

                        Text("Run `openclaw config get gateway.token` on your server to get the token.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 20)

                    Spacer()
                }
                .padding()
            }
            .background(Color.openClawBackground)
            .navigationTitle("OpenClaw")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                loadStoredCredentials()
            }
        }
    }

    private var isValid: Bool {
        !gatewayURL.isEmpty && !gatewayToken.isEmpty && gatewayURL.isValidWebSocketURL
    }

    private func loadStoredCredentials() {
        gatewayURL = GatewayAuth.shared.gatewayURL ?? ""
        gatewayToken = GatewayAuth.shared.gatewayToken ?? ""
    }

    private func connect() {
        guard isValid else {
            error = "Please enter a valid WebSocket URL (ws:// or wss://)"
            return
        }

        error = nil
        isConnecting = true

        Task {
            await appViewModel.connect(url: gatewayURL, token: gatewayToken)
            isConnecting = false
        }
    }
}

#Preview {
    ConnectView()
        .environment(AppViewModel())
}
