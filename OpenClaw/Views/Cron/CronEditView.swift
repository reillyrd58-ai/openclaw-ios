import SwiftUI

struct CronEditView: View {
    @Environment(AppViewModel.self) private var appViewModel
    @Environment(SubscriptionManager.self) private var subscriptionManager
    @Environment(\.dismiss) private var dismiss

    let job: CronJob?
    var isNew: Bool = false

    // Form state
    @State private var name: String = ""
    @State private var schedule: String = ""
    @State private var command: String = ""
    @State private var enabled: Bool = true
    @State private var isSaving: Bool = false
    @State private var isDeleting: Bool = false
    @State private var error: String?
    @State private var showDeleteConfirm: Bool = false
    @State private var showSchedulePicker: Bool = false
    @State private var showPaywall: Bool = false

    private var cronViewModel: CronViewModel {
        appViewModel.cronViewModel
    }

    var body: some View {
        Group {
            if subscriptionManager.hasProAccess {
                cronEditContent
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
            Text("Cron job scheduling is available with OpenClaw Pro.")
        } actions: {
            Button {
                showPaywall = true
            } label: {
                Text("Upgrade to Pro")
                    .fontWeight(.semibold)
            }
            .buttonStyle(.borderedProminent)
        }
        .navigationTitle(isNew ? "New Cron Job" : "Edit Job")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
        }
    }

    private var cronEditContent: some View {
        Form {
            // MARK: - Basic Info
            Section("Job Details") {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Name")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("e.g. Daily backup", text: $name)
                }

                Toggle("Enabled", isOn: $enabled)
            }

            // MARK: - Schedule
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Cron Schedule")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Presets") {
                            showSchedulePicker = true
                        }
                        .font(.caption)
                    }

                    TextField("* * * * *", text: $schedule)
                        .font(.system(.body, design: .monospaced))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }

                // Human-readable description
                if !schedule.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(describeSchedule(schedule))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

            } header: {
                Text("Schedule")
            } footer: {
                Text("Format: minute hour day month weekday (e.g. `0 9 * * 1` = Monday 9 AM)")
                    .font(.caption2)
            }

            // MARK: - Command
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Command")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    TextEditor(text: $command)
                        .font(.system(.body, design: .monospaced))
                        .frame(minHeight: 80)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
            } header: {
                Text("Command")
            } footer: {
                Text("Shell command, script path, or tool invocation to run on schedule")
                    .font(.caption2)
            }

            // MARK: - Last Run Info (existing jobs)
            if let job = job, !isNew {
                Section("Run History") {
                    if let lastRun = job.lastRunAt {
                        LabeledContent("Last Run") {
                            Text(lastRun.fullTimestampString)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let status = job.lastRunStatus {
                        LabeledContent("Last Status") {
                            HStack(spacing: 4) {
                                Image(systemName: status.icon)
                                    .font(.caption)
                                    .foregroundStyle(runStatusColor(status))
                                Text(status.rawValue.capitalized)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if let next = job.nextRunAt {
                        LabeledContent("Next Run") {
                            Text(next.relativeString)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    LabeledContent("Job ID") {
                        Text(job.id)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.tertiary)
                            .textSelection(.enabled)
                    }
                }
            }

            // MARK: - Error
            if let error = error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }

            // MARK: - Delete (existing jobs)
            if !isNew {
                Section {
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        if isDeleting {
                            HStack {
                                ProgressView().scaleEffect(0.8)
                                Text("Deleting…")
                            }
                        } else {
                            Label("Delete Job", systemImage: "trash")
                        }
                    }
                    .disabled(isDeleting || isSaving)
                }
            }
        }
        .navigationTitle(isNew ? "New Cron Job" : "Edit Job")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    Task { await save() }
                } label: {
                    if isSaving {
                        ProgressView().scaleEffect(0.8)
                    } else {
                        Text("Save").fontWeight(.semibold)
                    }
                }
                .disabled(isSaving || isDeleting || !isValid)
            }
        }
        .onAppear {
            populateFromJob()
        }
        // Delete confirmation
        .confirmationDialog("Delete \"\(name)\"?", isPresented: $showDeleteConfirm) {
            Button("Delete Job", role: .destructive) {
                Task { await deleteJob() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This action cannot be undone.")
        }
        // Schedule presets
        .sheet(isPresented: $showSchedulePicker) {
            SchedulePresetsSheet { preset in
                schedule = preset
                showSchedulePicker = false
            }
        }
    }

    // MARK: - Helpers

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        !schedule.trimmingCharacters(in: .whitespaces).isEmpty &&
        !command.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func populateFromJob() {
        guard let job = job else { return }
        name = job.name
        schedule = job.schedule
        command = job.command
        enabled = job.enabled
    }

    private func save() async {
        error = nil
        isSaving = true

        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedSchedule = schedule.trimmingCharacters(in: .whitespaces)
        let trimmedCommand = command.trimmingCharacters(in: .whitespaces)

        var success: Bool

        if isNew {
            success = await cronViewModel.addJob(
                name: trimmedName,
                schedule: trimmedSchedule,
                command: trimmedCommand
            )
        } else if var updatedJob = job {
            updatedJob.name = trimmedName
            updatedJob.schedule = trimmedSchedule
            updatedJob.command = trimmedCommand
            updatedJob.enabled = enabled
            success = await cronViewModel.updateJob(updatedJob)
        } else {
            success = false
        }

        isSaving = false

        if success {
            dismiss()
        } else {
            error = cronViewModel.error ?? "Failed to save job"
        }
    }

    private func deleteJob() async {
        guard let job = job else { return }
        isDeleting = true
        let success = await cronViewModel.deleteJob(job)
        isDeleting = false

        if success {
            dismiss()
        } else {
            error = cronViewModel.error ?? "Failed to delete job"
        }
    }

    private func runStatusColor(_ status: CronRunStatus) -> Color {
        switch status {
        case .success: return .green
        case .failure: return .red
        case .running: return .blue
        case .skipped: return .orange
        case .unknown: return .gray
        }
    }

    private func describeSchedule(_ s: String) -> String {
        let parts = s.split(separator: " ", omittingEmptySubsequences: false)
        guard parts.count >= 5 else { return s }

        let m = String(parts[0])
        let h = String(parts[1])
        let dom = String(parts[2])
        let mon = String(parts[3])
        let dow = String(parts[4])

        if s == "* * * * *"     { return "Every minute" }
        if s == "*/5 * * * *"   { return "Every 5 minutes" }
        if s == "*/15 * * * *"  { return "Every 15 minutes" }
        if s == "*/30 * * * *"  { return "Every 30 minutes" }
        if s == "0 * * * *"     { return "Every hour at :00" }
        if s == "0 0 * * *"     { return "Daily at midnight" }
        if s == "0 8 * * *"     { return "Daily at 8:00 AM" }
        if s == "0 9 * * 1"     { return "Every Monday at 9:00 AM" }
        if s == "0 0 * * 0"     { return "Weekly on Sunday" }
        if s == "0 0 1 * *"     { return "Monthly on the 1st" }

        if m != "*" && h != "*" && dom == "*" && mon == "*" && dow == "*" {
            return "Daily at \(h.count == 1 ? "0" + h : h):\(m.count == 1 ? "0" + m : m)"
        }

        return s
    }
}

// MARK: - Schedule Presets Sheet

struct SchedulePresetsSheet: View {
    let onSelect: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    private let presets: [(String, String)] = [
        ("Every minute",     "* * * * *"),
        ("Every 5 minutes",  "*/5 * * * *"),
        ("Every 15 minutes", "*/15 * * * *"),
        ("Every 30 minutes", "*/30 * * * *"),
        ("Every hour",       "0 * * * *"),
        ("Daily at midnight","0 0 * * *"),
        ("Daily at 6 AM",    "0 6 * * *"),
        ("Daily at 8 AM",    "0 8 * * *"),
        ("Daily at noon",    "0 12 * * *"),
        ("Daily at 6 PM",    "0 18 * * *"),
        ("Every Monday 9 AM","0 9 * * 1"),
        ("Weekly (Sunday)",  "0 0 * * 0"),
        ("Monthly (1st)",    "0 0 1 * *"),
    ]

    var body: some View {
        NavigationStack {
            List(presets, id: \.1) { label, value in
                Button {
                    onSelect(value)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(label)
                                .foregroundStyle(.primary)
                            Text(value)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
            }
            .navigationTitle("Schedule Presets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview {
    NavigationStack {
        CronEditView(job: nil, isNew: true)
    }
    .environment(AppViewModel())
}
