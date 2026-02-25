import Foundation

// MARK: - Channel

struct Channel: Identifiable, Equatable {
    let id: String
    let type: ChannelType
    let name: String
    let status: ChannelStatus
    let connectedAt: Date?
    let error: String?
    let config: [String: Any]?

    var displayName: String {
        if !name.isEmpty {
            return name
        }
        return type.displayName
    }

    /// Whether this channel uses QR-code-based login (WhatsApp, Telegram)
    var needsQRLogin: Bool {
        (type == .whatsapp || type == .telegram) &&
        (status == .disconnected || status == .error)
    }

    static func == (lhs: Channel, rhs: Channel) -> Bool {
        lhs.id == rhs.id &&
        lhs.type == rhs.type &&
        lhs.status == rhs.status
    }
}

// MARK: - Channel Type

enum ChannelType: String, CaseIterable {
    case whatsapp
    case telegram
    case discord
    case slack
    case web
    case cli
    case api
    case unknown

    var displayName: String {
        switch self {
        case .whatsapp:
            return "WhatsApp"
        case .telegram:
            return "Telegram"
        case .discord:
            return "Discord"
        case .slack:
            return "Slack"
        case .web:
            return "Web"
        case .cli:
            return "CLI"
        case .api:
            return "API"
        case .unknown:
            return "Unknown"
        }
    }

    var icon: String {
        switch self {
        case .whatsapp:
            return "phone.fill"
        case .telegram:
            return "paperplane.fill"
        case .discord:
            return "bubble.left.and.bubble.right.fill"
        case .slack:
            return "number"
        case .web:
            return "globe"
        case .cli:
            return "terminal"
        case .api:
            return "server.rack"
        case .unknown:
            return "questionmark.circle"
        }
    }

    var color: String {
        switch self {
        case .whatsapp:
            return "green"
        case .telegram:
            return "blue"
        case .discord:
            return "indigo"
        case .slack:
            return "purple"
        case .web:
            return "orange"
        case .cli:
            return "gray"
        case .api:
            return "cyan"
        case .unknown:
            return "gray"
        }
    }
}

// MARK: - Channel Status

enum ChannelStatus: String {
    case connected
    case disconnected
    case reconnecting
    case error
    case paused
    case unknown

    var icon: String {
        switch self {
        case .connected:
            return "checkmark.circle.fill"
        case .disconnected:
            return "xmark.circle.fill"
        case .reconnecting:
            return "arrow.triangle.2.circlepath"
        case .error:
            return "exclamationmark.triangle.fill"
        case .paused:
            return "pause.circle.fill"
        case .unknown:
            return "questionmark.circle"
        }
    }

    var displayName: String {
        switch self {
        case .connected:
            return "Connected"
        case .disconnected:
            return "Disconnected"
        case .reconnecting:
            return "Reconnecting"
        case .error:
            return "Error"
        case .paused:
            return "Paused"
        case .unknown:
            return "Unknown"
        }
    }
}

// MARK: - Conversion from Gateway Data

extension Channel {
    static func from(data: ChannelData) -> Channel {
        let channelType = ChannelType(rawValue: data.type.lowercased()) ?? .unknown
        let status = ChannelStatus(rawValue: data.status.lowercased()) ?? .unknown

        return Channel(
            id: data.id,
            type: channelType,
            name: data.name ?? "",
            status: status,
            connectedAt: data.connectedAt.map { Date(timeIntervalSince1970: Double($0) / 1000) },
            error: data.error,
            config: data.config?.dictionaryValue
        )
    }
}
