import Foundation

// MARK: - Node

struct Node: Identifiable, Equatable {
    let id: String
    let name: String
    let status: NodeStatus
    let connectedAt: Date?
    let lastSeenAt: Date?
    let platform: String?
    let version: String?

    var displayName: String {
        if !name.isEmpty {
            return name
        }
        return id.prefix(12).description
    }

    var lastSeenString: String {
        guard let date = lastSeenAt else { return "Never" }
        return date.relativeString
    }

    var platformIcon: String {
        guard let platform = platform?.lowercased() else { return "desktopcomputer" }
        switch platform {
        case "macos", "darwin":
            return "laptopcomputer"
        case "linux":
            return "server.rack"
        case "windows":
            return "pc"
        case "ios":
            return "iphone"
        case "android":
            return "smartphone"
        default:
            return "desktopcomputer"
        }
    }

    static func == (lhs: Node, rhs: Node) -> Bool {
        lhs.id == rhs.id &&
        lhs.status == rhs.status
    }
}

// MARK: - Node Status

enum NodeStatus: String {
    case online
    case offline
    case unknown

    var icon: String {
        switch self {
        case .online:
            return "circle.fill"
        case .offline:
            return "circle"
        case .unknown:
            return "questionmark.circle"
        }
    }

    var displayName: String {
        switch self {
        case .online:
            return "Online"
        case .offline:
            return "Offline"
        case .unknown:
            return "Unknown"
        }
    }
}

// MARK: - Conversion from Gateway Data

extension Node {
    static func from(data: NodeData) -> Node {
        let status = NodeStatus(rawValue: data.status.lowercased()) ?? .unknown

        return Node(
            id: data.id,
            name: data.name ?? "",
            status: status,
            connectedAt: data.connectedAt.map { Date(timeIntervalSince1970: Double($0) / 1000) },
            lastSeenAt: data.lastSeenAt.map { Date(timeIntervalSince1970: Double($0) / 1000) },
            platform: data.platform,
            version: data.version
        )
    }
}
