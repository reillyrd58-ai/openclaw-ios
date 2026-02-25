import Foundation

// MARK: - Channels View Model

@MainActor
@Observable
final class ChannelsViewModel {
    // MARK: - State

    var channels: [Channel] = []
    var isLoading: Bool = false
    var error: String?

    // MARK: - Private

    private let gateway = GatewayClient.shared

    // MARK: - Actions

    func loadChannels() async {
        isLoading = true
        error = nil

        do {
            let response = try await gateway.send(method: "channels.status")

            if response.ok, let payload = response.payload {
                if let channelsArray = payload.dictionaryValue?["channels"] as? [[String: Any]] {
                    let data = try JSONSerialization.data(withJSONObject: channelsArray)
                    let channelData = try JSONDecoder().decode([ChannelData].self, from: data)
                    channels = channelData.map { Channel.from(data: $0) }
                }
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    func refresh() async {
        await loadChannels()
    }
}
