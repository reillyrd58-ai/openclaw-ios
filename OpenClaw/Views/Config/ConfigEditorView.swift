import SwiftUI

struct ConfigEditorView: View {
    @Environment(AppViewModel.self) private var appViewModel
    @Environment(SubscriptionManager.self) private var subscriptionManager
    @State private var config: String = ""
    @State private var isLoading = false
    @State private var error: String?
    @State private var successMessage: String?
    @State private var showApplyConfirmation = false
    @State private var showPaywall = false

    private let gateway = GatewayClient.shared

    var body: some View {
        Group {
            if subscriptionManager.hasProAccess {
                configEditorContent
            } else {
                proFeatureLockedView
            }
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
    }

    private var proFeatureLockedView: some View {
        ContentUnavailableView {
            Label("Pro Feature", systemImage: "crown.fill")
        } description: {
            Text("Gateway configuration editing is available with OpenClaw Pro.")
        } actions: {
            Button {
                showPaywall = true
            } label: {
                Text("Upgrade to Pro")
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
        }
        .navigationTitle("Configuration")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var configEditorContent: some View {
        VStack(spacing: 0) {
            // Editor
            ScrollView {
                TextEditor(text: $config)
                    .font(.system(.body, design: .monospaced))
                    .frame(minHeight: 400)
                    .padding(8)
            }
            .background(Color.openClawSecondary)

            Divider()

            // Status bar
            HStack {
                if let error = error {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(1)
                } else if let success = successMessage {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(success)
                        .font(.caption)
                        .foregroundStyle(.green)
                } else if isLoading {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("Loading...")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Edit configuration below")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text("\(config.count) chars")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color.openClawSecondary)
        }
        .navigationTitle("Configuration")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        Task {
                            await loadConfig()
                        }
                    } label: {
                        Label("Reload", systemImage: "arrow.clockwise")
                    }

                    Button {
                        formatJSON()
                    } label: {
                        Label("Format JSON", systemImage: "text.alignleft")
                    }

                    Divider()

                    Button {
                        showApplyConfirmation = true
                    } label: {
                        Label("Apply & Restart", systemImage: "bolt.fill")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .confirmationDialog("Apply Configuration", isPresented: $showApplyConfirmation) {
            Button("Apply & Restart Gateway", role: .destructive) {
                Task {
                    await applyConfig()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will apply the new configuration and restart the gateway. All connections will be temporarily interrupted.")
        }
        .task {
            await loadConfig()
        }
    }

    private func loadConfig() async {
        isLoading = true
        error = nil
        successMessage = nil

        do {
            let response = try await gateway.send(method: "config.get")

            if response.ok, let payload = response.payload {
                if let configDict = payload.dictionaryValue {
                    let data = try JSONSerialization.data(withJSONObject: configDict, options: [.prettyPrinted, .sortedKeys])
                    config = String(data: data, encoding: .utf8) ?? "{}"
                }
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    private func formatJSON() {
        guard let data = config.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data),
              let formatted = try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]),
              let string = String(data: formatted, encoding: .utf8) else {
            error = "Invalid JSON"
            return
        }

        config = string
        successMessage = "JSON formatted"

        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            successMessage = nil
        }
    }

    private func applyConfig() async {
        guard let configData = config.data(using: .utf8),
              let configDict = try? JSONSerialization.jsonObject(with: configData) as? [String: Any] else {
            error = "Invalid JSON"
            return
        }

        isLoading = true
        error = nil
        successMessage = nil

        do {
            let params: [String: Any] = ["config": configDict]
            let response = try await gateway.request(method: "config.apply", params: params)

            if response.ok {
                successMessage = "Configuration applied. Gateway restarting..."
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }
}

#Preview {
    NavigationStack {
        ConfigEditorView()
    }
    .environment(AppViewModel())
}
