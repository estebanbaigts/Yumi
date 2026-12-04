import Foundation

/// What Yumi needs, each from 0 (empty) to 100 (full).
enum Need: String, Codable, CaseIterable, Sendable {
    case hunger, sleep, hygiene, mood, health
}

/// His five needs. They go down with real time, whether the app is open or not, and they act on
/// one another: dirty for too long, he falls ill; hungry or tired, he gets grumpy. He never dies:
/// his health stops at `healthFloor`, and at worst he sulks.
struct Needs: Codable, Equatable, Sendable {
    // Each stays within its bounds however it is changed (`needs.mood += 10` included)
    var hunger: Double = 80 { didSet { hunger = min(100, max(0, hunger)) } }
    var sleep: Double = 80 { didSet { sleep = min(100, max(0, sleep)) } }
    var hygiene: Double = 80 { didSet { hygiene = min(100, max(0, hygiene)) } }
    var mood: Double = 80 { didSet { mood = min(100, max(0, mood)) } }
    var health: Double = 100 { didSet { health = min(100, max(Self.healthFloor, health)) } }

    static let healthFloor: Double = 20
    /// Below this, he sulks: he answers less and refuses some games.
    static let sulkBelow: Double = 25
    /// Below this, a need shows as low on the home screen.
    static let lowBelow: Double = 30

    subscript(need: Need) -> Double {
        get {
            switch need {
            case .hunger: hunger
            case .sleep: sleep
            case .hygiene: hygiene
            case .mood: mood
            case .health: health
            }
        }
        set {
            let floor = need == .health ? Self.healthFloor : 0
            let value = min(100, max(floor, newValue))
            switch need {
            case .hunger: hunger = value
            case .sleep: sleep = value
            case .hygiene: hygiene = value
            case .mood: mood = value
            case .health: health = value
            }
        }
    }

    var isSulking: Bool { mood < Self.sulkBelow }

    /// The needs that show as low, most urgent first.
    var low: [Need] {
        Need.allCases.filter { self[$0] < Self.lowBelow }.sorted { self[$0] < self[$1] }
    }

    /// Points lost per hour while he is awake, before the needs act on one another.
    static let awakeLoss: [Need: Double] = [.hunger: 4, .sleep: 3, .hygiene: 2.5, .mood: 3, .health: 0]

    /// Lets `seconds` pass. Computed in slices of at most a quarter of an hour, so that a need
    /// crossing a threshold acts on the others from that moment on, even after a long absence.
    mutating func pass(_ seconds: TimeInterval, asleep: Bool) {
        var left = max(0, seconds) / 3600
        while left > 0 {
            let hours = min(left, 0.25)
            step(hours: hours, asleep: asleep)
            left -= hours
        }
    }

    private mutating func step(hours: Double, asleep: Bool) {
        var change: [Need: Double] = [:]
        for need in Need.allCases { change[need] = -(Self.awakeLoss[need] ?? 0) }
        if asleep {
            // Asleep: he rests, gets hungry and dirty more slowly, and his mood holds
            change[.sleep] = 12
            change[.hunger, default: 0] /= 2
            change[.hygiene, default: 0] /= 2
            change[.mood] = 0
        }
        // The needs act on one another
        if hygiene < 25 { change[.health, default: 0] -= 1.5 }
        if hunger < 15 {
            change[.health, default: 0] -= 1
            change[.mood, default: 0] -= 2
        }
        if !asleep, sleep < 15 { change[.mood, default: 0] -= 2 }
        if hunger > 50, hygiene > 50, sleep > 50 { change[.health, default: 0] += 0.5 }
        for (need, perHour) in change { self[need] += perHour * hours }
    }
}
