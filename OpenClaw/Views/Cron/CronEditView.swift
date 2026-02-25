import SwiftUI

struct CronEditView: View {
    @Environment(\.dismiss) private var dismiss
    var job: CronJob?
    var isNew: Bool = false

    var body: some View {
        NavigationStack {
            Text("Edit Cron Job")
                .navigationTitle(job == nil ? "New Job" : "Edit Job")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
        }
    }
}
