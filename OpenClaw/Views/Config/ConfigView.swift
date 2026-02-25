import SwiftUI

struct ConfigView: View {
    @Environment(AppViewModel.self) private var appViewModel

    var body: some View {
        List {
            // Config Editor
            NavigationLink {
                ConfigEditorView()
            } label: {
                Label("Configuration", systemImage: "doc.text")
            }

            // Cron Jobs
            NavigationLink {
                CronListView()
            } label: {
                Label("Cron Jobs", systemImage: "clock")
            }

            // Skills
            NavigationLink {
                SkillsView()
            } label: {
                Label("Skills", systemImage: "star")
            }

            // Settings
            Section {
                NavigationLink {
                    SettingsView()
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
            }
        }
        .navigationTitle("Config")
    }
}

#Preview {
    NavigationStack {
        ConfigView()
    }
    .environment(AppViewModel())
}
