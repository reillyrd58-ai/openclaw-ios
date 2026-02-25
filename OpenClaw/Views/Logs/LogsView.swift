import SwiftUI

struct LogsView: View {
    @Environment(AppViewModel.self) private var appViewModel

    @State private var searchText: String = ""
    @State private var selectedLevel: LogLevel? = nil
    @State private var autoScroll: Bool = true
    @State private var isStartingTail: Bool = false

    private var filteredLogs: [LogEntry] {
        appViewModel.logEntries.filter { entry in
            let matchesSearch = searchText.isEmpty ||
                (entry.message?.localizedCaseInsensitiveContains(searchText) == true) ||
                (entry.source?.localizedCaseInsensitiveContains(searchText) == true)

            let matchesLevel: Bool
            if let level = selectedLevel {
                matchesLevel = (entry.level?.lowercased() == level.rawValue)
            } else {
                matchesLevel = true
            }

            return matchesSearch && matchesLevel
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Filter bar
            filterBar

            Divider()

            if filteredLogs.isEmpty {
                emptyState
            } else {
                logList
            }
        }
        .navigationTitle("Logs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        Task {
                            isStartingTail = true
                            await appViewModel.startLogTail()
                            isStartingTail = false
                        }
                    } label: {
                        Label(
                            isStartingTail ? "Starting…" : "Start Tail",
                            systemImage: "play.fill"
                        )
                    }
                    .disabled(isStartingTail)

                    Divider()

                    Toggle("Auto-scroll", isOn: $autoScroll)

                    Divider()

                    Button(role: .destructive) {
                        appViewModel.clearLogs()
                    } label: {
                        Label("Clear Logs", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .task {
            if appViewModel.logEntries.isEmpty {
                await appViewModel.startLogTail()
            }
        }
    }

    // MARK: - Filter Bar

    @ViewBuilder
    private var filterBar: some View {
        VStack(spacing: 8) {
            // Search
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Filter logs…", text: $searchText)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.openClawSecondary)
            .cornerRadius(8)

            // Level filter
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    LevelFilterChip(label: "All", isSelected: selectedLevel == nil) {
                        selectedLevel = nil
                    }
                    ForEach(LogLevel.allCases, id: \.self) { level in
                        LevelFilterChip(
                            label: level.displayName,
                            color: level.color,
                            isSelected: selectedLevel == level
                        ) {
                            selectedLevel = selectedLevel == level ? nil : level
                        }
                    }
                }
                .padding(.horizontal, 2)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color.openClawBackground)
    }

    // MARK: - Log List

    @ViewBuilder
    private var logList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(filteredLogs.enumerated()), id: \.offset) { _, entry in
                        LogEntryRow(entry: entry)
                            .id(entry.timestamp ?? 0)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .background(Color.black.opacity(0.03))
            .onChange(of: appViewModel.logEntries.count) { _, _ in
                if autoScroll, let last = filteredLogs.last {
                    withAnimation(.none) {
                        proxy.scrollTo(last.timestamp ?? 0, anchor: .bottom)
                    }
                }
            }
        }
    }

    // MARK: - Empty State

    @ViewBuilder
    private var emptyState: some View {
        ContentUnavailableView(
            searchText.isEmpty ? "No Logs" : "No Matching Logs",
            systemImage: "doc.text",
            description: Text(
                searchText.isEmpty
                    ? "Tap the menu to start tailing gateway logs"
                    : "Try adjusting your search or filter"
            )
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Log Entry Row

struct LogEntryRow: View {
    let entry: LogEntry

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            // Level badge
            Text(levelLabel)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .padding(.horizontal, 4)
                .padding(.vertical, 2)
                .background(levelColor.opacity(0.2))
                .foregroundStyle(levelColor)
                .cornerRadius(3)
                .frame(width: 36)

            // Timestamp + source
            if let ts = entry.timestamp {
                let date = Date(timeIntervalSince1970: Double(ts) / 1000)
                Text(date.timestampString)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .frame(width: 62, alignment: .leading)
            }

            if let source = entry.source, !source.isEmpty {
                Text("[\(source)]")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: 80, alignment: .leading)
            }

            // Message
            Text(entry.message ?? "")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
        .padding(.horizontal, 4)
    }

    private var levelLabel: String {
        switch entry.level?.lowercased() {
        case "error", "err":  return "ERR"
        case "warn":          return "WRN"
        case "info":          return "INF"
        case "debug":         return "DBG"
        case "verbose":       return "VRB"
        default:              return entry.level?.prefix(3).uppercased() ?? "???"
        }
    }

    private var levelColor: Color {
        switch entry.level?.lowercased() {
        case "error", "err": return .red
        case "warn":         return .orange
        case "info":         return .blue
        case "debug":        return .secondary
        case "verbose":      return .purple
        default:             return .secondary
        }
    }
}

// MARK: - Level Filter Chip

struct LevelFilterChip: View {
    let label: String
    var color: Color = .blue
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption)
                .fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isSelected ? color.opacity(0.2) : Color.secondary.opacity(0.1))
                .foregroundStyle(isSelected ? color : .secondary)
                .cornerRadius(14)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(isSelected ? color.opacity(0.5) : Color.clear, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Log Level

enum LogLevel: String, CaseIterable {
    case error
    case warn
    case info
    case debug
    case verbose

    var displayName: String {
        switch self {
        case .error:   return "Error"
        case .warn:    return "Warn"
        case .info:    return "Info"
        case .debug:   return "Debug"
        case .verbose: return "Verbose"
        }
    }

    var color: Color {
        switch self {
        case .error:   return .red
        case .warn:    return .orange
        case .info:    return .blue
        case .debug:   return .secondary
        case .verbose: return .purple
        }
    }
}

#Preview {
    NavigationStack {
        LogsView()
    }
    .environment(AppViewModel())
}
