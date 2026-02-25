import Foundation
import SwiftUI

// MARK: - Date Extensions

extension Date {
    var relativeString: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }

    var timestampString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: self)
    }

    var fullTimestampString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: self)
    }
}

// MARK: - String Extensions

extension String {
    var isValidWebSocketURL: Bool {
        guard let url = URL(string: self) else { return false }
        return url.scheme == "ws" || url.scheme == "wss"
    }

    func truncated(to length: Int, trailing: String = "...") -> String {
        if self.count > length {
            return String(self.prefix(length)) + trailing
        }
        return self
    }
}

// MARK: - Data Extensions

extension Data {
    var hexString: String {
        return map { String(format: "%02x", $0) }.joined()
    }

    init?(hexString: String) {
        let len = hexString.count / 2
        var data = Data(capacity: len)
        var index = hexString.startIndex
        for _ in 0..<len {
            let nextIndex = hexString.index(index, offsetBy: 2)
            guard let byte = UInt8(hexString[index..<nextIndex], radix: 16) else {
                return nil
            }
            data.append(byte)
            index = nextIndex
        }
        self = data
    }
}

// MARK: - View Extensions

extension View {
    func monospaced() -> some View {
        self.font(.system(.body, design: .monospaced))
    }

    func monospacedSmall() -> some View {
        self.font(.system(.caption, design: .monospaced))
    }

    @ViewBuilder
    func `if`<Content: View>(_ condition: Bool, transform: (Self) -> Content) -> some View {
        if condition {
            transform(self)
        } else {
            self
        }
    }
}

// MARK: - Color Extensions

extension Color {
    static let openClawBackground = Color(uiColor: UIColor.systemBackground)
    static let openClawSecondary = Color(uiColor: UIColor.secondarySystemBackground)
    static let openClawTertiary = Color(uiColor: UIColor.tertiarySystemBackground)
    static let openClawAccent = Color.blue
    static let openClawSuccess = Color.green
    static let openClawWarning = Color.orange
    static let openClawError = Color.red

    static let userBubble = Color.blue.opacity(0.8)
    static let assistantBubble = Color(uiColor: UIColor.secondarySystemBackground)
    static let toolCallBackground = Color(uiColor: UIColor.tertiarySystemBackground)
}

// MARK: - JSON Pretty Print

extension Encodable {
    var prettyJSON: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(self),
              let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return string
    }
}

extension Dictionary where Key == String {
    var prettyJSON: String {
        guard let data = try? JSONSerialization.data(withJSONObject: self, options: [.prettyPrinted, .sortedKeys]),
              let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return string
    }
}

// MARK: - UUID Extension

extension UUID {
    var shortString: String {
        return String(uuidString.prefix(8))
    }
}

// MARK: - TimeInterval Extensions

extension TimeInterval {
    var formattedDuration: String {
        let hours = Int(self) / 3600
        let minutes = (Int(self) % 3600) / 60
        let seconds = Int(self) % 60

        if hours > 0 {
            return String(format: "%dh %dm", hours, minutes)
        } else if minutes > 0 {
            return String(format: "%dm %ds", minutes, seconds)
        } else {
            return String(format: "%ds", seconds)
        }
    }
}
