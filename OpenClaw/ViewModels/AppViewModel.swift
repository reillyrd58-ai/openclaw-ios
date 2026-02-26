import Foundation
import SwiftUI
import Combine

// MARK: - App State

enum AppState {
    case loading
    case needsSetup
    case connecting
    case pairing(requestId: String)
    case connected
    case error(String)
}

// MARK: - App View Model

@MainActor
@Observable
final class AppViewModel {
    // MARK: - State

    var appState: AppState = .loading
    var selectedTab: Tab = .chat
    var selectedSidebarItem: SidebarItem = .chat
    var showSettings = false

    // Child view models
    let chatViewModel = ChatViewModel()
    let sessionsViewModel = SessionsViewModel()
    let channelsViewModel = ChannelsViewModel()
    let cronViewModel = CronViewModel()
    let settingsViewModel = SettingsViewModel()

    // System state
    var systemStatus: SystemStatus?
    var connectedInstances: [PresenceInstance] = []
    var availableModels: [ModelInfo] = []
    var execApprovals: [ExecApprovalRequest] = []
    var logEntries: [LogEntry] = []

    // MARK: - Private

    private let gateway = GatewayClient.shared
    private var cancellables = Set<AnyCancellable>()

    // MARK: - Initialization

    init() {
        setupEventHandlers()
    }

    // MARK: - Lifecycle

    func onAppear() async {
        observeConnectionState()

        if GatewayAuth.shared.isConfigured {
            appState = .connecting
            await gateway.connect()
        } else {
            appState = .needsSetup
        }
    }

    func onDisappear() {
        cancellables.removeAll()
    }

    /// Called when the app returns to the foreground (scene becomes active).
    func onSceneActive() async {
        guard GatewayAuth.shared.isConfigured else { return }
        guard gateway.connectionState == .disconnected else { return }
        appState = .connecting
        await gateway.reconnect()
    }

    // MARK: - Connection

    func connect(url: String, token: String) async {
        GatewayAuth.shared.gatewayURL = url
        GatewayAuth.shared.gatewayToken = token

        appState = .connecting
        await gateway.connect()
    }

    func disconnect() {
        gateway.disconnect()
        appState = .needsSetup
    }

    func reconnect() async {
        appState = .connecting
        await gateway.reconnect()
    }

    // MARK: - Event Handlers

    private func setupEventHandlers() {
        gateway.onChatEvent = { [weak self] eventName, payload in
            Task { @MainActor in
                self?.chatViewModel.handleChatEvent(eventName: eventName, payload: payload)
            }
        }

        gateway.onExecApprovalRequested = { [weak self] request in
            Task { @MainActor in
                self?.execApprovals.append(request)
            }
        }

        gateway.onLogEntry = { [weak self] entry in
            Task { @MainActor in
                self?.logEntries.append(entry)
                // Keep only last 500 entries
                if self?.logEntries.count ?? 0 > 500 {
                    self?.logEntries.removeFirst()
                }
            }
        }
    }

    private func observeConnectionState() {
        gateway.$connectionState
            .removeDuplicates()
            .sink { [weak self] state in
                Task { @MainActor [weak self] in
                    await self?.handleConnectionStateChange(state)
                }
            }
            .store(in: &cancellables)
    }

    private func handleConnectionStateChange(_ state: ConnectionState) async {
        switch state {
        case .disconnected:
            if case .error = appState {
                // Keep showing error
            } else if GatewayAuth.shared.isConfigured {
                appState = .connecting
            } else {
                appState = .needsSetup
            }

        case .connecting, .waitingForChallenge, .authenticating:
            appState = .connecting

        case .waitingForPairing(let requestId):
            appState = .pairing(requestId: requestId)

        case .connected:
            appState = .connected
            await loadInitialData()
        }

        // Check for errors
        if let error = gateway.lastError {
            if case .pairing = appState {
                // Don't override pairing state with error
            } else if state == .disconnected {
                // On auth errors, go back to setup so user can re-enter credentials
                let lower = error.lowercased()
                if lower.contains("unauthorized") || lower.contains("token_mismatch") || lower.contains("auth") {
                    appState = .needsSetup
                } else {
                    appState = .error(error)
                }
            }
        }
    }

    // MARK: - Data Loading

    private func loadInitialData() async {
        async let sessions: () = sessionsViewModel.loadSessions()
        async let channels: () = channelsViewModel.loadChannels()
        async let status: () = loadSystemStatus()
        async let presence: () = loadPresence()
        async let models: () = loadModels()

        _ = await (sessions, channels, status, presence, models)

        // Select first session if none selected
        if chatViewModel.selectedSessionKey == nil,
           let firstSession = sessionsViewModel.sessions.first {
            chatViewModel.selectedSessionKey = firstSession.key
            await chatViewModel.loadHistory()
        }
    }

    func loadSystemStatus() async {
        do {
            let response = try await gateway.send(method: "status")
            if response.ok, let payload = response.payload {
                let data = try JSONSerialization.data(withJSONObject: payload.value)
                let status = try JSONDecoder().decode(SystemStatusResponse.self, from: data)
                systemStatus = SystemStatus(
                    version: status.version ?? "Unknown",
                    uptime: status.uptime ?? 0,
                    status: status.status ?? "Unknown"
                )
            }
        } catch {
            print("[App] Failed to load status: \(error)")
        }
    }

    func loadPresence() async {
        do {
            let response = try await gateway.send(method: "system-presence")
            if response.ok, let payload = response.payload {
                let data = try JSONSerialization.data(withJSONObject: payload.value)
                // Response can be either { instances: [...] } or a bare array
                if payload.arrayValue != nil {
                    connectedInstances = try JSONDecoder().decode([PresenceInstance].self, from: data)
                } else {
                    let decoded = try JSONDecoder().decode(SystemPresenceResponse.self, from: data)
                    connectedInstances = decoded.instances
                }
            }
        } catch {
            print("[App] Failed to load presence: \(error)")
        }
    }

    func loadModels() async {
        do {
            let response = try await gateway.send(method: "models.list")
            if response.ok, let payload = response.payload {
                let data = try JSONSerialization.data(withJSONObject: payload.value)
                let decoded = try JSONDecoder().decode(ModelsListResponse.self, from: data)
                availableModels = decoded.models
            }
        } catch {
            print("[App] Failed to load models: \(error)")
        }
    }

    // MARK: - Exec Approvals

    func resolveApproval(_ approval: ExecApprovalRequest, approved: Bool) async {
        do {
            let params = ExecApprovalResolveParams(id: approval.id, approved: approved, reason: nil)
            _ = try await gateway.request(method: "exec.approval.resolve", params: params)
            execApprovals.removeAll { $0.id == approval.id }
        } catch {
            print("[App] Failed to resolve approval: \(error)")
        }
    }

    // MARK: - Logs

    func startLogTail() async {
        do {
            _ = try await gateway.send(method: "logs.tail")
        } catch {
            print("[App] Failed to start log tail: \(error)")
        }
    }

    func clearLogs() {
        logEntries.removeAll()
    }
}

// MARK: - Tab

enum Tab: String, CaseIterable {
    case chat
    case sessions
    case channels
    case config
    case tools
    case status

    var title: String {
        switch self {
        case .chat:
            return "Chat"
        case .sessions:
            return "Sessions"
        case .channels:
            return "Channels"
        case .config:
            return "Config"
        case .tools:
            return "Tools"
        case .status:
            return "Status"
        }
    }

    var icon: String {
        switch self {
        case .chat:
            return "bubble.left.fill"
        case .sessions:
            return "list.bullet"
        case .channels:
            return "antenna.radiowaves.left.and.right"
        case .config:
            return "gearshape.fill"
        case .tools:
            return "wrench.and.screwdriver.fill"
        case .status:
            return "bolt.fill"
        }
    }
}

// MARK: - System Status

struct SystemStatus {
    let version: String
    let uptime: Double
    let status: String

    var uptimeString: String {
        uptime.formattedDuration
    }
}
