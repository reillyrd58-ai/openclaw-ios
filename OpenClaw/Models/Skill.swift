import Foundation

// MARK: - Skill

struct Skill: Identifiable, Equatable {
    let id: String
    let name: String
    let description: String
    var enabled: Bool
    let version: String?

    static func == (lhs: Skill, rhs: Skill) -> Bool {
        lhs.id == rhs.id &&
        lhs.enabled == rhs.enabled
    }
}

// MARK: - Conversion from Gateway Data

extension Skill {
    static func from(data: SkillData) -> Skill {
        Skill(
            id: data.id,
            name: data.name,
            description: data.description ?? "",
            enabled: data.enabled,
            version: data.version
        )
    }
}
