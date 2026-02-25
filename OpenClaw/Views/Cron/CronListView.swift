import SwiftUI

struct CronListView: View {
    @Environment(AppViewModel.self) private var appViewModel
    @State private var showAddSheet = false

    private var cronViewModel: CronViewModel {
        appViewModel.cronViewModel
    }

    var body: some View {
        List {
            if cronViewModel.jobs.isEmpty {
                if cronViewModel.isLoading {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                } else {
                    ContentUnavailableView(
                        "No Cron Jobs",
                        systemImage: "clock",
                        description: Text("Add scheduled tasks to automate your gateway")
                    )
                }
            } else {
                ForEach(cronViewModel.jobs) { job in
                    NavigationLink {
                        CronEditView(job: job, isNew: false)
                    } label: {
                        CronJobRow(job: job) {
                            Task {
                                await cronViewModel.toggleJob(job)
                            }
                        } onRun: {
                            Task {
                                await cronViewModel.runJob(job)
                            }
                        }
                    }
                }
                .onDelete { indexSet in
                    for index in indexSet {
                        let job = cronViewModel.jobs[index]
                        Task {
                            await cronViewModel.deleteJob(job)
                        }
                    }
                }
            }
        }
        .navigationTitle("Cron Jobs")
        .refreshable {
            await cronViewModel.loadJobs()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAddSheet = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            NavigationStack {
                CronEditView(job: nil, isNew: true)
            }
        }
        .task {
            await cronViewModel.loadJobs()
        }
    }
}

// MARK: - Cron Job Row

struct CronJobRow: View {
    let job: CronJob
    let onToggle: () -> Void
    let onRun: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                // Name and status
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(job.name)
                            .font(.body)
                            .fontWeight(.medium)

                        if !job.enabled {
                            Text("Disabled")
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.secondary.opacity(0.3))
                                .cornerRadius(4)
                        }
                    }

                    Text(job.scheduleDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Toggle
                Toggle("", isOn: Binding(
                    get: { job.enabled },
                    set: { _ in onToggle() }
                ))
                .labelsHidden()
            }

            // Command preview
            if !job.command.isEmpty {
                Text(job.command)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            // Last run info
            HStack(spacing: 16) {
                if let status = job.lastRunStatus {
                    HStack(spacing: 4) {
                        Image(systemName: status.icon)
                            .font(.caption2)
                            .foregroundStyle(statusColor(for: status))
                        Text("Last: \(job.lastRunString)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                HStack(spacing: 4) {
                    Image(systemName: "clock")
                        .font(.caption2)
                    Text("Next: \(job.nextRunString)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    onRun()
                } label: {
                    Image(systemName: "play.fill")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }

    private func statusColor(for status: CronRunStatus) -> Color {
        switch status {
        case .success:
            return .green
        case .failure:
            return .red
        case .running:
            return .blue
        case .skipped:
            return .orange
        case .unknown:
            return .gray
        }
    }
}

#Preview {
    NavigationStack {
        CronListView()
    }
    .environment(AppViewModel())
}
