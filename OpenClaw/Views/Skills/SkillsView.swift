import SwiftUI

struct SkillsView: View {
    @Environment(AppViewModel.self) private var appViewModel

    private var cronViewModel: CronViewModel {
        appViewModel.cronViewModel
    }

    var body: some View {
        List {
            if cronViewModel.skills.isEmpty {
                if cronViewModel.isLoading {
                    HStack {
                        Spacer()
                        ProgressView()
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                } else {
                    ContentUnavailableView(
                        "No Skills Installed",
                        systemImage: "star",
                        description: Text("Install skills on your gateway to see them here")
                    )
                }
            } else {
                ForEach(cronViewModel.skills) { skill in
                    SkillRow(skill: skill) {
                        Task {
                            await cronViewModel.toggleSkill(skill)
                        }
                    }
                }
            }
        }
        .navigationTitle("Skills")
        .navigationBarTitleDisplayMode(.large)
        .refreshable {
            await cronViewModel.loadSkills()
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await cronViewModel.loadSkills() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
            }
        }
        .task {
            await cronViewModel.loadSkills()
        }
    }
}

// MARK: - Skill Row

struct SkillRow: View {
    let skill: Skill
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(skill.enabled ? Color.blue.opacity(0.15) : Color.secondary.opacity(0.1))
                    .frame(width: 40, height: 40)

                Image(systemName: "star.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(skill.enabled ? .blue : .secondary)
            }

            // Info
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(skill.name)
                        .font(.body)
                        .fontWeight(.medium)
                        .foregroundStyle(skill.enabled ? .primary : .secondary)

                    if let version = skill.version, !version.isEmpty {
                        Text(version)
                            .font(.caption2)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.2))
                            .cornerRadius(4)
                            .foregroundStyle(.secondary)
                    }
                }

                if !skill.description.isEmpty {
                    Text(skill.description)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

            Spacer()

            // Toggle
            Toggle("", isOn: Binding(
                get: { skill.enabled },
                set: { _ in onToggle() }
            ))
            .labelsHidden()
        }
        .padding(.vertical, 4)
        .opacity(skill.enabled ? 1.0 : 0.7)
    }
}

#Preview {
    NavigationStack {
        SkillsView()
    }
    .environment(AppViewModel())
}
