import SwiftUI

struct SettingsView: View {
    @Environment(AppViewModel.self) private var appViewModel
    @Environment(SubscriptionManager.self) private var subscriptionManager
    @Environment(\.dismiss) private var dismiss

    @State private var gatewayURL: String = ""
    @State private var gatewayToken: String = ""
    @State private var showToken: Bool = false
    @State private var showDisconnectConfirm: Bool = false
    @State private var showClearConfirm: Bool = false
    @State private var showResetIdentityConfirm: Bool = false
    @State private var showUpdateConfirm: Bool = false
    @State private var isSaving: Bool = false
    @State private var isUpdating: Bool = false
    @State private var successMessage: String?
    @State private var errorMessage: String?

    private var settingsVM: SettingsViewModel {
        appViewModel.settingsViewModel
    }

    var body: some View {
        Form {
            // MARK: - Subscription
            Section {
                NavigationLink {
                    SubscriptionStatusView()
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(subscriptionManager.hasProAccess ? Color.yellow.opacity(0.2) : Color.secondary.opacity(0.2))
                                .frame(width: 36, height: 36)

                            Image(systemName: subscriptionManager.hasProAccess ? "crown.fill" : "person.fill")
                                .font(.body)
                                .foregroundStyle(subscriptionManager.hasProAccess ? .yellow : .secondary)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(subscriptionManager.currentPlan.displayName)
                                .font(.body)
                                .fontWeight(.medium)

                            Text(subscriptionManager.hasProAccess ? "All features unlocked" : "Tap to upgrade")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Subscription")
            }

            // MARK: - Connection
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Gateway URL")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("ws://192.168.1.x:18789", text: $gatewayURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .font(.system(.body, design: .monospaced))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Authentication Token")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack {
                        if showToken {
                            TextField("Token", text: $gatewayToken)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.system(.body, design: .monospaced))
                        } else {
                            SecureField("Token", text: $gatewayToken)
                                .font(.system(.body, design: .monospaced))
                        }
                        Button {
                            showToken.toggle()
                        } label: {
                            Image(systemName: showToken ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Status
                HStack {
                    Circle()
                        .fill(connectionColor)
                        .frame(width: 8, height: 8)
                    Text(connectionStatusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }

                // Save / Reconnect
                Button {
                    saveAndReconnect()
                } label: {
                    if isSaving {
                        HStack {
                            ProgressView().scaleEffect(0.8)
                            Text("Connecting...")
                        }
                    } else {
                        Label("Save & Reconnect", systemImage: "bolt.fill")
                    }
                }
                .disabled(isSaving || !isURLValid)

            } header: {
                Text("Connection")
            } footer: {
                if let err = errorMessage {
                    Text(err).foregroundStyle(.red)
                } else if let success = successMessage {
                    Text(success).foregroundStyle(.green)
                }
            }

            // MARK: - Device Identity
            Section {
                LabeledContent("Device ID") {
                    Text(settingsVM.deviceId.truncated(to: 16))
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                LabeledContent("Public Key") {
                    Text(settingsVM.devicePublicKey.prefix(20).description + "…")
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                Button(role: .destructive) {
                    showResetIdentityConfirm = true
                } label: {
                    Label("Reset Device Identity", systemImage: "key.slash")
                        .foregroundStyle(.red)
                }

            } header: {
                Text("Device Identity")
            } footer: {
                Text("Resetting device identity requires re-pairing with your gateway.")
            }

            // MARK: - Gateway Management
            Section("Gateway") {
                Button {
                    showUpdateConfirm = true
                } label: {
                    if isUpdating {
                        HStack {
                            ProgressView().scaleEffect(0.8)
                            Text("Triggering update...")
                        }
                    } else {
                        Label("Update & Restart Gateway", systemImage: "arrow.down.circle")
                    }
                }
                .disabled(isUpdating)

                Button(role: .destructive) {
                    showDisconnectConfirm = true
                } label: {
                    Label("Disconnect", systemImage: "xmark.circle")
                        .foregroundStyle(.red)
                }
            }

            // MARK: - Danger Zone
            Section {
                Button(role: .destructive) {
                    showClearConfirm = true
                } label: {
                    Label("Clear All Stored Data", systemImage: "trash")
                        .foregroundStyle(.red)
                }
            } header: {
                Text("Danger Zone")
            } footer: {
                Text("Removes all credentials and local data. You will need to reconnect.")
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            gatewayURL = GatewayAuth.shared.gatewayURL ?? ""
            gatewayToken = GatewayAuth.shared.gatewayToken ?? ""
        }
        // Disconnect
        .confirmationDialog("Disconnect from Gateway?", isPresented: $showDisconnectConfirm) {
            Button("Disconnect", role: .destructive) {
                appViewModel.disconnect()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You will need to reconnect to use OpenClaw.")
        }
        // Reset identity
        .confirmationDialog("Reset Device Identity?", isPresented: $showResetIdentityConfirm) {
            Button("Reset Identity", role: .destructive) {
                settingsVM.resetDeviceIdentity()
                successMessage = "Device identity reset. Reconnecting..."
                Task {
                    await appViewModel.reconnect()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will generate a new device keypair. You will need to approve the new device on your gateway.")
        }
        // Clear data
        .confirmationDialog("Clear All Data?", isPresented: $showClearConfirm) {
            Button("Clear All Data", role: .destructive) {
                settingsVM.clearAllData()
                appViewModel.disconnect()
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("All credentials and settings will be removed. This cannot be undone.")
        }
        // Update
        .confirmationDialog("Update Gateway?", isPresented: $showUpdateConfirm) {
            Button("Update & Restart", role: .destructive) {
                Task { await triggerUpdate() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The gateway will update and restart. All connections will be briefly interrupted.")
        }
    }

    // MARK: - Helpers

    private var isURLValid: Bool {
        !gatewayURL.isEmpty && gatewayURL.isValidWebSocketURL
    }

    private var connectionColor: Color {
        switch appViewModel.appState {
        case .connected: return .green
        case .connecting: return .orange
        case .error: return .red
        default: return .gray
        }
    }

    private var connectionStatusText: String {
        switch appViewModel.appState {
        case .connected: return "Connected"
        case .connecting: return "Connecting…"
        case .pairing: return "Waiting for pairing approval"
        case .error(let msg): return "Error: \(msg)"
        default: return "Disconnected"
        }
    }

    private func saveAndReconnect() {
        guard isURLValid else {
            errorMessage = "Invalid WebSocket URL (use ws:// or wss://)"
            return
        }
        errorMessage = nil
        successMessage = nil
        isSaving = true

        Task {
            await appViewModel.connect(url: gatewayURL, token: gatewayToken)
            isSaving = false
            successMessage = "Reconnecting…"
            dismiss()
        }
    }

    private func triggerUpdate() async {
        isUpdating = true
        errorMessage = nil
        let success = await settingsVM.triggerUpdate()
        isUpdating = false

        if success {
            successMessage = "Update triggered. Gateway is restarting."
        } else if let err = settingsVM.error {
            errorMessage = err
        }
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
    .environment(AppViewModel())
}
