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
                MainTabView()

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

// MARK: - Main Tab View

struct MainTabView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        @Bindable var vm = appViewModel

        Group {
            if UIDevice.current.userInterfaceIdiom == .pad {
                iPadSidebarView()
            } else {
                iPhoneTabView()
            }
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

    @ViewBuilder
    private func iPhoneTabView() -> some View {
        TabView(selection: Binding(
            get: { appViewModel.selectedTab },
            set: { appViewModel.selectedTab = $0 }
        )) {
            NavigationStack {
                ChatView()
            }
            .tabItem {
                Label(Tab.chat.title, systemImage: Tab.chat.icon)
            }
            .tag(Tab.chat)

            NavigationStack {
                SessionsListView()
            }
            .tabItem {
                Label(Tab.sessions.title, systemImage: Tab.sessions.icon)
            }
            .tag(Tab.sessions)

            NavigationStack {
                ChannelsView()
            }
            .tabItem {
                Label(Tab.channels.title, systemImage: Tab.channels.icon)
            }
            .tag(Tab.channels)

            NavigationStack {
                ConfigView()
            }
            .tabItem {
                Label(Tab.config.title, systemImage: Tab.config.icon)
            }
            .tag(Tab.config)

            NavigationStack {
                ToolsView()
            }
            .tabItem {
                Label(Tab.tools.title, systemImage: Tab.tools.icon)
            }
            .badge(appViewModel.execApprovals.isEmpty ? 0 : appViewModel.execApprovals.count)
            .tag(Tab.tools)

            NavigationStack {
                StatusView()
            }
            .tabItem {
                Label(Tab.status.title, systemImage: Tab.status.icon)
            }
            .tag(Tab.status)
        }
    }

    @ViewBuilder
    private func iPadSidebarView() -> some View {
        NavigationSplitView {
            List(selection: Binding(
                get: { appViewModel.selectedTab },
                set: { if let tab = $0 { appViewModel.selectedTab = tab } }
            )) {
                ForEach(Tab.allCases, id: \.self) { tab in
                    Label(tab.title, systemImage: tab.icon)
                        .tag(tab)
                }
            }
            .navigationTitle("OpenClaw")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        appViewModel.showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
        } detail: {
            switch appViewModel.selectedTab {
            case .chat:
                ChatView()
            case .sessions:
                SessionsListView()
            case .channels:
                ChannelsView()
            case .config:
                ConfigView()
            case .tools:
                ToolsView()
            case .status:
                StatusView()
            }
        }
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

// MARK: - Tools View (Container)

struct ToolsView: View {
    var body: some View {
        List {
            NavigationLink {
                NodesView()
            } label: {
                Label("Nodes", systemImage: "server.rack")
            }

            NavigationLink {
                ExecApprovalsView()
            } label: {
                Label("Exec Approvals", systemImage: "checkmark.shield")
            }

            NavigationLink {
                LogsView()
            } label: {
                Label("Logs", systemImage: "doc.text")
            }
        }
        .navigationTitle("Tools")
    }
}

// MARK: - Status View

struct StatusView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        List {
            Section("Gateway") {
                if let status = appViewModel.systemStatus {
                    LabeledContent("Version", value: status.version)
                    LabeledContent("Uptime", value: status.uptimeString)
                    LabeledContent("Status", value: status.status)
                } else {
                    Text("Loading...")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Connected Instances (\(appViewModel.connectedInstances.count))") {
                if appViewModel.connectedInstances.isEmpty {
                    Text("No other instances connected")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(appViewModel.connectedInstances) { instance in
                        HStack {
                            Image(systemName: platformIcon(for: instance.platform))
                                .foregroundStyle(.blue)
                            VStack(alignment: .leading) {
                                Text(instance.client ?? instance.id.prefix(8).description)
                                    .font(.body)
                                if let role = instance.role {
                                    Text(role)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }

            Section("Available Models (\(appViewModel.availableModels.count))") {
                if appViewModel.availableModels.isEmpty {
                    Text("No models available")
                        .foregroundStyle(.secondary)
                } else {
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
        }
        .navigationTitle("Status")
        .refreshable {
            await appViewModel.loadSystemStatus()
            await appViewModel.loadPresence()
            await appViewModel.loadModels()
        }
    }

    private func platformIcon(for platform: String?) -> String {
        guard let platform = platform?.lowercased() else { return "desktopcomputer" }
        switch platform {
        case "ios":
            return "iphone"
        case "macos", "darwin":
            return "laptopcomputer"
        case "web":
            return "globe"
        case "cli":
            return "terminal"
        default:
            return "desktopcomputer"
        }
    }
}

// MARK: - Exec Approvals View

struct ExecApprovalsView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        List {
            if appViewModel.execApprovals.isEmpty {
                ContentUnavailableView(
                    "No Pending Approvals",
                    systemImage: "checkmark.shield",
                    description: Text("Execution approval requests will appear here")
                )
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

                        if let description = approval.description {
                            Text(description)
                                .font(.caption)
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
        .navigationTitle("Exec Approvals")
    }
}

#Preview {
    ContentView()
        .environment(AppViewModel())
}
