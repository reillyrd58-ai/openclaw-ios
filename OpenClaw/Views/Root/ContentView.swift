import SwiftUI

struct ContentView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        Group {
            switch appViewModel.appState {
            case .loading:
                LoadingView()

            case .needsSetup:
                ConnectView()

            case .connecting:
                ConnectingView()

            case .pairing(let requestId):
                PairingView(requestId: requestId)

            case .connected:
                MainNavigationView()

            case .error(let message):
                ErrorView(message: message)
            }
        }
        .task {
            await appViewModel.onAppear()
        }
    }
}

// MARK: - Loading View

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("Loading...")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.openClawBackground)
    }
}

// MARK: - Connecting View

struct ConnectingView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: 48))
                .foregroundStyle(.blue)

            Text("Connecting to Gateway")
                .font(.title2)
                .fontWeight(.semibold)

            ProgressView()

            Text("Establishing secure connection...")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.openClawBackground)
    }
}

// MARK: - Error View

struct ErrorView: View {
    let message: String
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.red)

            Text("Connection Error")
                .font(.title2)
                .fontWeight(.semibold)

            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            HStack(spacing: 16) {
                Button("Retry") {
                    Task {
                        await appViewModel.reconnect()
                    }
                }
                .buttonStyle(.borderedProminent)

                Button("Settings") {
                    appViewModel.appState = .needsSetup
                }
                .buttonStyle(.bordered)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.openClawBackground)
    }
}

// MARK: - Sidebar Navigation Item

enum SidebarItem: String, Hashable, CaseIterable {
    // Chat
    case chat

    // Control
    case overview
    case channels
    case instances
    case sessions
    case cronJobs

    // Agent
    case agents
    case skills
    case nodes

    // Settings
    case config
    case debug
    case logs

    var title: String {
        switch self {
        case .chat: return "Chat"
        case .overview: return "Overview"
        case .channels: return "Channels"
        case .instances: return "Instances"
        case .sessions: return "Sessions"
        case .cronJobs: return "Cron Jobs"
        case .agents: return "Agents"
        case .skills: return "Skills"
        case .nodes: return "Nodes"
        case .config: return "Config"
        case .debug: return "Debug"
        case .logs: return "Logs"
        }
    }

    var icon: String {
        switch self {
        case .chat: return "bubble.left.fill"
        case .overview: return "chart.bar.fill"
        case .channels: return "antenna.radiowaves.left.and.right"
        case .instances: return "circle.dotted.circle"
        case .sessions: return "text.bubble"
        case .cronJobs: return "clock.arrow.2.circlepath"
        case .agents: return "cpu"
        case .skills: return "hammer.fill"
        case .nodes: return "server.rack"
        case .config: return "gearshape.fill"
        case .debug: return "ant.fill"
        case .logs: return "doc.text.fill"
        }
    }

    var section: SidebarSection {
        switch self {
        case .chat: return .chat
        case .overview, .channels, .instances, .sessions, .cronJobs: return .control
        case .agents, .skills, .nodes: return .agent
        case .config, .debug, .logs: return .settings
        }
    }
}

enum SidebarSection: String, CaseIterable {
    case chat = "Chat"
    case control = "Control"
    case agent = "Agent"
    case settings = "Settings"

    var items: [SidebarItem] {
        SidebarItem.allCases.filter { $0.section == self }
    }
}

// MARK: - Main Navigation View

struct MainNavigationView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        @Bindable var vm = appViewModel

        NavigationSplitView {
            SidebarView()
        } detail: {
            DetailView()
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            ConnectionStatusBanner()
        }
        .sheet(isPresented: $vm.showSettings) {
            NavigationStack {
                SettingsView()
            }
        }
    }
}

// MARK: - Sidebar View

struct SidebarView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        @Bindable var vm = appViewModel

        List(selection: Binding(
            get: { appViewModel.selectedSidebarItem },
            set: { if let item = $0 { appViewModel.selectedSidebarItem = item } }
        )) {
            ForEach(SidebarSection.allCases, id: \.self) { section in
                Section(section.rawValue) {
                    ForEach(section.items, id: \.self) { item in
                        Label(item.title, systemImage: item.icon)
                            .tag(item)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("OpenClaw")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    Text("Connected")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    appViewModel.showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
            }
        }
    }
}

// MARK: - Detail View

struct DetailView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        switch appViewModel.selectedSidebarItem {
        case .chat:
            ChatView()
        case .overview:
            OverviewView()
        case .channels:
            ChannelsView()
        case .instances:
            InstancesView()
        case .sessions:
            SessionsListView()
        case .cronJobs:
            CronListView()
        case .agents:
            AgentsView()
        case .skills:
            SkillsView()
        case .nodes:
            NodesView()
        case .config:
            ConfigView()
        case .debug:
            DebugView()
        case .logs:
            LogsView()
        }
    }
}

// MARK: - Overview View

struct OverviewView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        List {
            Section("Gateway") {
                if let status = appViewModel.systemStatus {
                    LabeledContent("Version", value: status.version)
                    LabeledContent("Uptime", value: status.uptimeString)
                    LabeledContent("Status", value: status.status)
                } else {
                    ProgressView()
                }
            }

            Section("Health") {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("Gateway Online")
                }
                LabeledContent("Instances", value: "\(appViewModel.connectedInstances.count)")
                LabeledContent("Models", value: "\(appViewModel.availableModels.count)")
            }

            Section("Available Models (\(appViewModel.availableModels.count))") {
                ForEach(appViewModel.availableModels) { model in
                    HStack {
                        Circle()
                            .fill(model.available == true ? Color.green : Color.red)
                            .frame(width: 8, height: 8)
                        VStack(alignment: .leading) {
                            Text(model.name ?? model.id)
                                .font(.body)
                            if let provider = model.provider {
                                Text(provider)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Overview")
        .refreshable {
            await appViewModel.loadSystemStatus()
            await appViewModel.loadPresence()
            await appViewModel.loadModels()
        }
    }
}

// MARK: - Instances View

struct InstancesView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        List {
            if appViewModel.connectedInstances.isEmpty {
                ContentUnavailableView(
                    "No Instances",
                    systemImage: "circle.dotted.circle",
                    description: Text("No other instances are connected to the gateway")
                )
            } else {
                ForEach(appViewModel.connectedInstances) { instance in
                    HStack(spacing: 12) {
                        Image(systemName: platformIcon(for: instance.platform))
                            .font(.title2)
                            .foregroundStyle(.blue)
                            .frame(width: 36)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(instance.host ?? "Unknown")
                                .font(.headline)
                            if let platform = instance.platform {
                                Text(platform)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            if let version = instance.version {
                                Text("v\(version)")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                        }

                        Spacer()

                        if let role = instance.role {
                            Text(role)
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.blue.opacity(0.15))
                                .foregroundStyle(.blue)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Instances")
        .refreshable {
            await appViewModel.loadPresence()
        }
    }

    private func platformIcon(for platform: String?) -> String {
        guard let platform = platform?.lowercased() else { return "desktopcomputer" }
        if platform.contains("macos") || platform.contains("darwin") { return "laptopcomputer" }
        if platform.contains("ios") { return "iphone" }
        if platform.contains("linux") { return "server.rack" }
        return "desktopcomputer"
    }
}

// MARK: - Agents View

struct AgentsView: View {
    var body: some View {
        List {
            HStack(spacing: 12) {
                Image(systemName: "cpu")
                    .font(.title2)
                    .foregroundStyle(.purple)
                    .frame(width: 36)
                VStack(alignment: .leading) {
                    Text("main")
                        .font(.headline)
                    Text("Default agent")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Circle()
                    .fill(Color.green)
                    .frame(width: 8, height: 8)
            }
            .padding(.vertical, 4)
        }
        .navigationTitle("Agents")
    }
}

// MARK: - Debug View

struct DebugView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        List {
            Section("Connection") {
                LabeledContent("Gateway URL", value: GatewayAuth.shared.gatewayURL ?? "Not set")
                LabeledContent("Connection State", value: String(describing: GatewayClient.shared.connectionState))
                LabeledContent("Device ID", value: String(DeviceIdentity.shared.deviceId.prefix(16)) + "…")
            }

            Section("Exec Approvals") {
                if appViewModel.execApprovals.isEmpty {
                    Text("No pending approvals")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appViewModel.execApprovals) { approval in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Image(systemName: "terminal")
                                    .foregroundStyle(.orange)
                                Text(approval.tool ?? "Unknown Tool")
                                    .font(.headline)
                            }

                            if let command = approval.command {
                                Text(command)
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }

                            HStack {
                                Button("Approve") {
                                    Task {
                                        await appViewModel.resolveApproval(approval, approved: true)
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.green)

                                Button("Deny") {
                                    Task {
                                        await appViewModel.resolveApproval(approval, approved: false)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .tint(.red)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .navigationTitle("Debug")
    }
}

// MARK: - Connection Status Banner

struct ConnectionStatusBanner: View {
    @Environment(AppViewModel.self) private var appViewModel

    private var bannerState: BannerState? {
        switch appViewModel.appState {
        case .connecting:
            return .init(message: "Reconnecting…", color: .orange, icon: "arrow.triangle.2.circlepath", spinning: true)
        case .error(let msg):
            return .init(message: msg, color: .red, icon: "exclamationmark.triangle.fill", spinning: false)
        default:
            return nil
        }
    }

    var body: some View {
        if let state = bannerState {
            HStack(spacing: 6) {
                if state.spinning {
                    ProgressView()
                        .scaleEffect(0.6)
                        .tint(.white)
                } else {
                    Image(systemName: state.icon)
                        .font(.caption2)
                        .foregroundStyle(.white)
                }
                Text(state.message)
                    .font(.caption2)
                    .fontWeight(.medium)
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity)
            .background(state.color.opacity(0.9))
            .transition(.move(edge: .top).combined(with: .opacity))
            .animation(.easeInOut(duration: 0.25), value: bannerState?.message)
        }
    }

    struct BannerState: Equatable {
        let message: String
        let color: Color
        let icon: String
        let spinning: Bool
    }
}

#Preview {
    ContentView()
        .environment(AppViewModel())
}
