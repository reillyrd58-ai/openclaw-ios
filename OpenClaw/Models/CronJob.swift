import Foundation

// MARK: - Cron Job

struct CronJob: Identifiable, Equatable {
    let id: String
    var name: String
    var schedule: String
    var enabled: Bool
    var command: String
    let lastRunAt: Date?
    let lastRunStatus: CronRunStatus?
    let nextRunAt: Date?

    var lastRunString: String {
        guard let date = lastRunAt else { return "Never" }
        return date.relativeString
    }

    var nextRunString: String {
        guard let date = nextRunAt else { return "Not scheduled" }
        return date.relativeString
    }

    var scheduleDescription: String {
        // Parse common cron patterns
        let parts = schedule.split(separator: " ")
        guard parts.count >= 5 else { return schedule }

        let minute = String(parts[0])
        let hour = String(parts[1])
        let dayOfMonth = String(parts[2])
        let month = String(parts[3])
        let dayOfWeek = String(parts[4])

        // Simple patterns
        if schedule == "* * * * *" {
            return "Every minute"
        }
        if schedule == "0 * * * *" {
            return "Every hour"
        }
        if schedule == "0 0 * * *" {
            return "Daily at midnight"
        }
        if schedule == "0 0 * * 0" {
            return "Weekly on Sunday"
        }
        if minute != "*" && hour != "*" && dayOfMonth == "*" && month == "*" && dayOfWeek == "*" {
            return "Daily at \(hour):\(minute.padding(toLength: 2, withPad: "0", startingAt: 0))"
        }

        return schedule
    }

    static func == (lhs: CronJob, rhs: CronJob) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Cron Run Status

enum CronRunStatus: String {
    case success
    case failure
    case running
    case skipped
    case unknown

    var icon: String {
        switch self {
        case .success:
            return "checkmark.circle.fill"
        case .failure:
            return "xmark.circle.fill"
        case .running:
            return "arrow.triangle.2.circlepath"
        case .skipped:
            return "forward.fill"
        case .unknown:
            return "questionmark.circle"
        }
    }
}

// MARK: - Conversion from Gateway Data

extension CronJob {
    static func from(data: CronJobData) -> CronJob {
        let status: CronRunStatus? = data.lastRunStatus.flatMap { CronRunStatus(rawValue: $0.lowercased()) }

        return CronJob(
            id: data.id,
            name: data.name,
            schedule: data.schedule,
            enabled: data.enabled,
            command: data.command ?? "",
            lastRunAt: data.lastRunAt.map { Date(timeIntervalSince1970: Double($0) / 1000) },
            lastRunStatus: status,
            nextRunAt: data.nextRunAt.map { Date(timeIntervalSince1970: Double($0) / 1000) }
        )
    }
}
