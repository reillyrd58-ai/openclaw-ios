import Foundation

// MARK: - Sessions View Model

@MainActor
@Observable
final class SessionsViewModel {
    // MARK: - State

    var sessions: [Session] = []
    var isLoading: Bool = false
    var error: String?

    // MARK: - Private

    private let gateway = GatewayClient.shared

    // MARK: - Actions

    func loadSessions() async {
        isLoading = true
        error = nil

        do {
            let response = try await gateway.send(method: "sessions.list")

            if response.ok, let payload = response.payload {
                if let sessionsArray = payload.dictionaryValue?["sessions"] as? [[String: Any]] {
                    let data = try JSONSerialization.data(withJSONObject: sessionsArray)
                    let sessionData = try JSONDecoder().decode([SessionData].self, from: data)
                    sessions = sessionData.map { Session.from(data: $0) }
                    sessions.sort { ($0.lastActivityAt ?? .distantPast) > ($1.lastActivityAt ?? .distantPast) }
                }
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    func patchSession(_ session: Session, thinking: Bool?, verbose: Bool?) async {
        do {
            let params: [String: Any] = [
                "sessionKey": session.key,
                "thinking": thinking as Any,
                "verbose": verbose as Any
            ].compactMapValues { $0 }

            let response = try await gateway.request(method: "sessions.patch", params: params)

            if response.ok {
                // Update local session
                if let index = sessions.firstIndex(where: { $0.id == session.id }) {
                    if let thinking = thinking {
                        sessions[index].thinking = thinking
                    }
                    if let verbose = verbose {
                        sessions[index].verbose = verbose
                    }
                }
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func session(for key: String) -> Session? {
        sessions.first { $0.key == key }
    }
}
