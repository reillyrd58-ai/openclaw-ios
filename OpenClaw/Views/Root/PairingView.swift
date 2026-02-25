import SwiftUI

struct PairingView: View {
    let requestId: String
    @Environment(AppViewModel.self) private var appViewModel
    @State private var copied = false

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // Icon
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.2))
                    .frame(width: 120, height: 120)

                Image(systemName: "link.badge.plus")
                    .font(.system(size: 48))
                    .foregroundStyle(.orange)
            }

            // Title
            VStack(spacing: 8) {
                Text("Pairing Required")
                    .font(.title)
                    .fontWeight(.bold)

                Text("This device needs to be approved before it can connect to the gateway.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            // Command Box
            VStack(spacing: 12) {
                Text("Run this command on your server:")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                HStack {
                    Text("openclaw devices approve \(requestId)")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer()

                    Button {
                        copyCommand()
                    } label: {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .foregroundStyle(copied ? .green : .blue)
                    }
                }
                .padding()
                .background(Color.openClawSecondary)
                .cornerRadius(8)
            }
            .padding(.horizontal)

            // Status
            HStack(spacing: 8) {
                ProgressView()
                Text("Waiting for approval...")
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Cancel Button
            Button("Cancel") {
                appViewModel.disconnect()
            }
            .buttonStyle(.bordered)
            .padding(.bottom, 40)
        }
        .padding()
        .background(Color.openClawBackground)
    }

    private func copyCommand() {
        UIPasteboard.general.string = "openclaw devices approve \(requestId)"
        copied = true

        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            copied = false
        }
    }
}

#Preview {
    PairingView(requestId: "abc123")
        .environment(AppViewModel())
}
