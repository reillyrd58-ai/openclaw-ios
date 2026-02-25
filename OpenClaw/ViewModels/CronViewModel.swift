import Foundation

// MARK: - Cron View Model

@MainActor
@Observable
final class CronViewModel {
    // MARK: - State

    var jobs: [CronJob] = []
    var isLoading: Bool = false
    var error: String?
    var skills: [Skill] = []

    // MARK: - Private

    private let gateway = GatewayClient.shared

    // MARK: - Cron Actions

    func loadJobs() async {
        isLoading = true
        error = nil

        do {
            let response = try await gateway.send(method: "cron.list")

            if response.ok, let payload = response.payload {
                if let jobsArray = payload.dictionaryValue?["jobs"] as? [[String: Any]] {
                    let data = try JSONSerialization.data(withJSONObject: jobsArray)
                    let jobData = try JSONDecoder().decode([CronJobData].self, from: data)
                    jobs = jobData.map { CronJob.from(data: $0) }
                }
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }

        isLoading = false
    }

    func addJob(name: String, schedule: String, command: String) async -> Bool {
        do {
            let params = CronAddParams(name: name, schedule: schedule, command: command, enabled: true)
            let response = try await gateway.request(method: "cron.add", params: params)

            if response.ok {
                await loadJobs()
                return true
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }
        return false
    }

    func updateJob(_ job: CronJob) async -> Bool {
        do {
            let params: [String: Any] = [
                "id": job.id,
                "name": job.name,
                "schedule": job.schedule,
                "command": job.command,
                "enabled": job.enabled
            ]

            let response = try await gateway.request(method: "cron.update", params: params)

            if response.ok {
                await loadJobs()
                return true
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }
        return false
    }

    func deleteJob(_ job: CronJob) async -> Bool {
        do {
            let params: [String: Any] = ["id": job.id]
            let response = try await gateway.request(method: "cron.delete", params: params)

            if response.ok {
                jobs.removeAll { $0.id == job.id }
                return true
            } else if let err = response.error {
                error = err.message
            }
        } catch {
            self.error = error.localizedDescription
        }
        return false
    }

    func toggleJob(_ job: CronJob) async {
        do {
            let method = job.enabled ? "cron.disable" : "cron.enable"
            let params: [String: Any] = ["id": job.id]
            let response = try await gateway.request(method: method, params: params)

            if response.ok {
                if let index = jobs.firstIndex(where: { $0.id == job.id }) {
                    jobs[index].enabled.toggle()
                }
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    func runJob(_ job: CronJob) async {
        do {
            let params: [String: Any] = ["id": job.id]
            _ = try await gateway.request(method: "cron.run", params: params)
            // Refresh to get updated status
            await loadJobs()
        } catch {
            self.error = error.localizedDescription
        }
    }

    // MARK: - Skills Actions

    func loadSkills() async {
        do {
            let response = try await gateway.send(method: "skills.list")

            if response.ok, let payload = response.payload {
                if let skillsArray = payload.dictionaryValue?["skills"] as? [[String: Any]] {
                    let data = try JSONSerialization.data(withJSONObject: skillsArray)
                    let skillData = try JSONDecoder().decode([SkillData].self, from: data)
                    skills = skillData.map { Skill.from(data: $0) }
                }
            }
        } catch {
            print("[Cron] Failed to load skills: \(error)")
        }
    }

    func toggleSkill(_ skill: Skill) async {
        do {
            let method = skill.enabled ? "skills.disable" : "skills.enable"
            let params: [String: Any] = ["id": skill.id]
            let response = try await gateway.request(method: method, params: params)

            if response.ok {
                if let index = skills.firstIndex(where: { $0.id == skill.id }) {
                    skills[index].enabled.toggle()
                }
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
