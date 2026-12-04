import Foundation

/// What the widgets know of Yumi: the app writes it in the app group each time he changes, the
/// widgets read it and project his needs over the next hours (they go down with real time,
/// whether the app is open or not). The texts are already in the person's language.
struct YumiCompanionSnapshot: Codable, Equatable, Sendable {
    var takenAt: Date
    var needs: Needs
    var asleep: Bool
    var level: Int
    var xp: Int
    var xpNeeded: Int
    /// « Enfant », « Ado gourmand »
    var stage: String
    /// « J'ai envie de sucré… »
    var craving: String?
    var streak: Int
    var coins: Int
    var anecdoteEmoji: String?
    /// Today's anecdote.
    var anecdoteTitle: String?
    var anecdoteRead: Bool
    /// Yesterday's quiz is still unanswered.
    var quizWaiting: Bool

    static let group = "group.app.yumi"

    private static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
    }

    private static var fileURL: URL? { folder?.appendingPathComponent("companion-widget.json") }

    static func load() -> YumiCompanionSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(YumiCompanionSnapshot.self, from: data)
    }

    func save() {
        guard let url = Self.fileURL, let data = try? JSONEncoder().encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// The needs projected to a later date (`Needs.pass`), for the timeline.
    func needs(at date: Date) -> Needs { project(to: date).needs }

    /// Whether he still sleeps then: like in the game, he wakes up once fully rested.
    func asleep(at date: Date) -> Bool { project(to: date).asleep }

    private func project(to date: Date) -> (needs: Needs, asleep: Bool) {
        var needs = needs
        var asleep = asleep
        var left = max(0, date.timeIntervalSince(takenAt))
        // By quarters of an hour, so that he can wake up on the way
        while left > 0 {
            let slice = min(left, 900)
            needs.pass(slice, asleep: asleep)
            if asleep, needs.sleep >= 100 { asleep = false }
            left -= slice
        }
        return (needs, asleep)
    }

    /// Below this, his health shows on his face.
    static let unwellBelow: Double = 50

    /// The picture to show for those needs: "asleep", "sulking", "unwell", "hungry", "happy".
    static func face(for needs: Needs, asleep: Bool) -> String {
        if asleep { return "asleep" }
        if needs.isSulking { return "sulking" }
        if needs.health < unwellBelow { return "unwell" }
        if needs.hunger < Needs.lowBelow { return "hungry" }
        return "happy"
    }

    /// Every picture the app draws for the widgets.
    static let faces = ["asleep", "sulking", "unwell", "hungry", "happy"]

    /// His picture, drawn by the app: `yumi-companion-happy.png`…
    static func pictureURL(_ face: String) -> URL? {
        folder?.appendingPathComponent("yumi-companion-\(face).png")
    }
}
