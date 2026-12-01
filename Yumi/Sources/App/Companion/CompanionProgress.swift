import Foundation

/// His level. The XP of a level starts again at 0 at each new level, and each level asks a little
/// more than the one before (level 14 asks 500, as in the mockups).
struct Progress: Codable, Equatable, Sendable {
    var level = 1
    /// XP earned within the current level.
    var xp = 0
    var totalXP = 0

    static func xpNeeded(forLevel level: Int) -> Int { 110 + (max(1, level) - 1) * 30 }

    var xpNeeded: Int { Self.xpNeeded(forLevel: level) }

    /// Adds XP and returns the levels reached on the way (several when a lot is won at once).
    mutating func gain(_ amount: Int) -> [Int] {
        guard amount > 0 else { return [] }
        totalXP += amount
        xp += amount
        var reached: [Int] = []
        while xp >= xpNeeded {
            xp -= xpNeeded
            level += 1
            reached.append(level)
        }
        return reached
    }
}

/// The days in a row he was visited. One visit a day counts; a missed day starts again at 1.
struct Streak: Codable, Equatable, Sendable {
    var days = 0
    /// The start of the last day counted, in the calendar of the visit.
    var lastDay: Date?
    var best = 0

    /// A visit at `now`. Returns true when it adds a day to the streak.
    mutating func visit(_ now: Date, calendar: Calendar) -> Bool {
        let today = calendar.startOfDay(for: now)
        if let lastDay {
            let gap = calendar.dateComponents([.day], from: lastDay, to: today).day ?? 0
            // Same day, or a clock gone back: nothing to count
            if gap <= 0 { return false }
            days = gap == 1 ? days + 1 : 1
        } else {
            days = 1
        }
        lastDay = today
        best = max(best, days)
        return true
    }
}

/// The three teens he can become, depending on how he is cared for.
enum Branch: String, Codable, CaseIterable, Sendable {
    /// Varied dishes.
    case gourmand
    /// Games.
    case sportif
    /// Anecdotes and quizzes.
    case savant
}

/// What he looks like. Always Yumi: each stage is the same character, retouched.
enum Stage: Codable, Equatable, Hashable, Sendable {
    case baby
    case child
    case teen(Branch)
    case adult(Branch)
}

struct BranchPoints: Codable, Equatable, Sendable {
    var gourmand = 0
    var sportif = 0
    var savant = 0

    subscript(branch: Branch) -> Int {
        get {
            switch branch {
            case .gourmand: gourmand
            case .sportif: sportif
            case .savant: savant
            }
        }
        set {
            switch branch {
            case .gourmand: gourmand = newValue
            case .sportif: sportif = newValue
            case .savant: savant = newValue
            }
        }
    }
}

struct Evolution: Codable, Equatable, Sendable {
    var stage: Stage = .baby
    var points = BranchPoints()

    static let childLevel = 10
    static let teenLevel = 25
    static let adultLevel = 50

    /// The branch he leans towards now. A tie goes to the first of `Branch.allCases`.
    var leaning: Branch {
        Branch.allCases.max { points[$0] < points[$1] || (points[$0] == points[$1] && Self.order($0) > Self.order($1)) } ?? .gourmand
    }

    private static func order(_ branch: Branch) -> Int { Branch.allCases.firstIndex(of: branch) ?? 0 }

    /// The share of each branch, from 0 to 1 (a third each before any care).
    func share(_ branch: Branch) -> Double {
        let total = Branch.allCases.reduce(0) { $0 + points[$1] }
        return total == 0 ? 1 / 3 : Double(points[branch]) / Double(total)
    }

    /// The stage his level gives. The teen's branch is chosen once, when he becomes one, and the
    /// adult keeps it.
    func stage(forLevel level: Int) -> Stage {
        let branch: Branch = switch stage {
        case .teen(let chosen), .adult(let chosen): chosen
        default: leaning
        }
        if level >= Self.adultLevel { return .adult(branch) }
        if level >= Self.teenLevel { return .teen(branch) }
        if level >= Self.childLevel { return .child }
        return .baby
    }

    /// Moves to the stage of `level`. Returns the new stage when he evolved.
    mutating func update(level: Int) -> Stage? {
        let next = stage(forLevel: level)
        guard next != stage else { return nil }
        stage = next
        return next
    }
}
