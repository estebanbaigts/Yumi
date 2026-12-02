import Foundation
import Observation
import SwiftUI

/// Yumi on the iPhone: one character for every screen, so he greets once per launch and keeps
/// his mood from one tab to the other. The game (`PhoneCompanion`) tells him how he feels and
/// what to say; he reacts to a tap and to the finger, and has the habits of the hour.
@MainActor
@Observable
final class PhoneCharacter {
    /// What he says under himself. Changes with a tap, and with what happens in the game.
    private(set) var remark: String = ""
    /// Seen by the screens: a bubble pops each time it changes.
    private(set) var remarkID = 0
    /// His last reaction, for the little Yumis of the other tabs to play it too.
    private(set) var reaction: PhoneReaction?

    /// False while the opening draws him: the screens hold him still, so that one engine is never
    /// run by two pictures at once.
    var onScreen = false
    /// Where the home screen draws him, in screen points: the opening lands him exactly there.
    @ObservationIgnored var homeFrame: CGRect?
    @ObservationIgnored let engine = BotEngine()
    @ObservationIgnored private var greeted = false
    @ObservationIgnored private var urgent: [String] = []
    @ObservationIgnored private var chatter: [String] = []
    @ObservationIgnored private var nextUrgent = 0
    /// The last things he said, never said again right away.
    @ObservationIgnored private var recent: [String] = []
    /// Every other tap says something urgent when there is: the rest of the time, he chats.
    @ObservationIgnored private var tapCount = 0
    @ObservationIgnored private var habitTask: Task<Void, Never>?
    @ObservationIgnored private var taps: [Date] = []
    @ObservationIgnored private var asleep = false
    @ObservationIgnored private var restingMood: YumiMood?

    /// The launch sequence already greeted: the first screen only sets him up.
    func greetedAtLaunch() {
        guard !greeted else { return }
        // The companion wears none of the Mac's costumes: the wardrobe comes with its own pieces
        greeted = true
        engine.setLook(accent: .current(), costume: .none)
        engine.setState(asleep ? .sleeping : .idle, force: true)
        habitLater()
    }

    /// The first screen shown at launch: hello, with his sound, once.
    func appear() {
        guard !greeted else { return }
        greeted = true
        engine.setLook(accent: .current(), costume: .none)
        engine.setState(asleep ? .sleeping : .idle, force: true)
        if !asleep { engine.greet() }
        habitLater()
    }

    /// How the game says he is: asleep or awake, and the face he keeps when nothing happens.
    func reflect(asleep: Bool, mood: YumiMood?) {
        let changed = asleep != self.asleep
        self.asleep = asleep
        restingMood = asleep ? nil : mood
        if changed || engine.state == .sleeping || engine.state == .idle {
            engine.setState(asleep ? .sleeping : .idle, force: changed)
        }
        engine.setMood(restingMood)
    }

    /// What he has to say: the urgent things (a craving, a need) and everything else. The first
    /// urgent line shows at once when it is new, unless he just reacted to something (`quiet`).
    func setLines(urgent: [String], chatter: [String], quiet: Bool = false) {
        self.chatter = chatter
        guard urgent != self.urgent else { return }
        let fresh = urgent.first.map { !self.urgent.contains($0) } ?? false
        self.urgent = urgent
        nextUrgent = 0
        if fresh, !quiet, let first = urgent.first {
            say(first)
            nextUrgent = 1
        }
    }

    /// The next thing to say on a tap: an urgent one every other time, otherwise a line of
    /// chatter he has not said lately.
    private func nextLine() -> String? {
        tapCount += 1
        if !urgent.isEmpty, tapCount % 2 == 1 {
            let line = urgent[nextUrgent % urgent.count]
            nextUrgent += 1
            return line
        }
        let fresh = chatter.filter { !recent.contains($0) && $0 != remark }
        return (fresh.isEmpty ? chatter.filter { $0 != remark } : fresh).randomElement() ?? urgent.first
    }

    /// A reaction to something the person did: a pose, a little sign above him, a face for a
    /// moment, a sound and a sentence.
    func react(pose: YumiPose? = nil, emote: BotEmote? = nil, mood: YumiMood? = nil, sound: String? = nil, line: String? = nil) {
        engine.setHabit(nil)
        if let pose { engine.play(pose) }
        if let emote { engine.triggerEmote(emote) }
        reaction = PhoneReaction(pose: pose, emote: emote, mood: mood, id: (reaction?.id ?? 0) + 1)
        if let sound { SoundEngine.shared.play(sound) }
        if let line { say(line) }
        guard let mood else { return }
        engine.setMood(mood)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            guard let self, !self.asleep else { return }
            self.engine.setMood(self.restingMood)
        }
    }

    /// A tap: the next thing he has to say, with a little jump. Three quick taps and he is dizzy
    /// (the engine counts them). Asleep, he only mumbles.
    func tapped() {
        if asleep {
            engine.triggerEmote(.yawn)
            SoundEngine.shared.play("yawn")
            say(loc("Chut… je dors."))
            return
        }
        engine.setHabit(nil)
        let now = Date()
        taps = taps.filter { now.timeIntervalSince($0) < 1.7 } + [now]
        if taps.count >= 3 {
            // Teased: his bounce, then dizzy for a moment
            taps = []
            engine.slap()
            SoundEngine.shared.play("dizzy")
            dizzy()
        } else {
            engine.play([.pop, .jump, .wave].randomElement() ?? .pop)
            engine.triggerEmote([.happy, .wink, .love].randomElement() ?? .happy)
            SoundEngine.shared.play("blip")
        }
        if let line = nextLine() { say(line) }
    }

    /// The finger on him or near him: he looks at it. `point` from -1 to 1 on each axis.
    func look(at point: CGPoint?) { engine.setGaze(point) }

    /// The three taps of `slap`: dizzy for a moment, then himself again.
    func dizzy() {
        engine.setState(.dizzy)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.4))
            guard let self else { return }
            self.engine.setState(self.asleep ? .sleeping : .idle)
        }
    }

    func say(_ text: String) {
        remark = text
        remarkID += 1
        recent.append(text)
        if recent.count > 12 { recent.removeFirst() }
    }

    /// After a while on screen, a habit of the hour for a few seconds: coffee in the morning,
    /// water at noon, tea in the evening, a book late. Then back to himself.
    private func habitLater() {
        habitTask?.cancel()
        habitTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 25...45)))
                guard let self, !Task.isCancelled, !self.asleep, self.engine.state == .idle else { continue }
                // Now and then he says something on his own, never the same as lately
                if self.onScreen, Bool.random(), let line = self.nextLine() { self.say(line) }
                self.engine.setHabit(Self.habitOfTheHour())
                try? await Task.sleep(for: .seconds(9))
                self.engine.setHabit(nil)
            }
        }
    }

    private static func habitOfTheHour(_ date: Date = Date()) -> YumiHabit {
        switch Calendar.current.component(.hour, from: date) {
        case 6..<11: .coffee
        case 11..<14: .water
        case 14..<17: [.headphones, .matcha, .juice].randomElement() ?? .juice
        case 17..<21: .tea
        default: .book
        }
    }
}

/// A reaction of his, played again by a little Yumi of another screen (`PhoneMiniYumi.mirror`).
struct PhoneReaction: Equatable {
    var pose: YumiPose?
    var emote: BotEmote?
    var mood: YumiMood?
    var id: Int
}
