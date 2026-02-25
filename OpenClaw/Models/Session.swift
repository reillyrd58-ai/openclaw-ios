import Foundation

// MARK: - Session

struct Session: Identifiable, Equatable {
    let id: String
    let key: String
    let name: String
    let channel: String?
    let channelId: String?
    let createdAt: Date?
    let lastActivityAt: Date?
    let messageCount: Int
    let model: String?
    var thinking: Bool
    var verbose: Bool

    var displayName: String {
        if !name.isEmpty {
            return name
        }
        if let channel = channel {
            return "\(channel) - \(key.prefix(8))"
        }
        return key.prefix(12).description
    }

    var lastActivityString: String {
        guard let date = lastActivityAt else { return "Never" }
        return date.relativeString
    }

    var channelIcon: String {
        guard let channel = channel?.lowercased() else { return "bubble.left" }
        switch channel {
        case "whatsapp":
            return "phone.fill"
        case "telegram":
            return "paperplane.fill"
        case "discord":
            return "bubble.left.and.bubble.right.fill"
        case "slack":
            return "number"
        case "web":
            return "globe"
        case "cli":
            return "terminal"
        default:
            return "bubble.left"
        }
    }

    static func == (lhs: Session, rhs: Session) -> Bool {
        lhs.id == rhs.id &&
        lhs.key == rhs.key &&
        lhs.name == rhs.name
    }
}

// MARK: - Conversion from Gateway Data

extension Session {
    static func from(data: SessionData) -> Session {
        Session(
            id: data.key,
            key: data.key,
            name: data.name ?? "",
            channel: data.channel,
            channelId: data.channelId,
            createdAt: data.createdAt.map { Date(timeIntervalSince1970: Double($0) / 1000) },
            lastActivityAt: data.lastActivityAt.map { Date(timeIntervalSince1970: Double($0) / 1000) },
            messageCount: data.messageCount ?? 0,
            model: data.model,
            thinking: data.thinking ?? false,
            verbose: data.verbose ?? false
        )
    }
}
