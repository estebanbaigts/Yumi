import Foundation
import Observation
import SwiftUI

/// Yumi on the iPhone: one character for every screen, so he greets once per launch and keeps
/// his mood from one tab to the other. He reacts to a tap and to the finger, and has the habits
/// of the hour.
@MainActor
@Observable
final class PhoneCharacter {
    /// What he says under himself, drawn from the day. Changes with a tap.
    private(set) var remark: String = ""
    /// Seen by the screens: a bubble pops each time it changes.
    private(set) var remarkID = 0

    /// False while the opening draws him: the screens hold him still, so that one engine is never
    /// run by two pictures at once.
    var onScreen = false
    /// Where the home screen draws him, in screen points: the opening lands him exactly there.
    @ObservationIgnored var homeFrame: CGRect?
    @ObservationIgnored let engine = BotEngine()
    @ObservationIgnored private var greeted = false
    @ObservationIgnored private var remarks: [String] = []
    @ObservationIgnored private var next = 0
    @ObservationIgnored private var habitTask: Task<Void, Never>?
    @ObservationIgnored private var taps: [Date] = []

    /// The launch sequence already greeted: the first screen only sets him up.
    func greetedAtLaunch() {
        guard !greeted else { return }
        greeted = true
        engine.setLook(accent: .current(), costume: .current())
        engine.setState(Self.isNight() ? .sleeping : .idle, force: true)
        sayFirst()
        habitLater()
    }

    /// The first screen shown at launch: hello, with his sound, once.
    func appear() {
        guard !greeted else { return }
        greeted = true
        engine.setLook(accent: .current(), costume: .current())
        if Self.isNight() {
            engine.setState(.sleeping, force: true)
            return
        }
        engine.setState(.idle, force: true)
        engine.greet()
        sayFirst()
        habitLater()
    }

    /// A tap: the next thing he has to say, with a little jump. Three quick taps and he is dizzy
    /// (the engine counts them).
    func tapped() {
        if engine.state == .sleeping {
            engine.setState(.idle)
            engine.play(.stretch)
            say(loc("Hmm… je suis là."))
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
        if !remarks.isEmpty {
            next = (next + 1) % remarks.count
            say(remarks[next])
        }
    }

    /// The finger on him or near him: he looks at it. `point` from -1 to 1 on each axis.
    func look(at point: CGPoint?) { engine.setGaze(point) }

    /// The three taps of `slap`: dizzy for a moment, then himself again.
    func dizzy() {
        engine.setState(.dizzy)
        Task { [engine] in
            try? await Task.sleep(for: .seconds(2.4))
            engine.setState(.idle)
        }
    }

    /// What he says while the tabs are being built: one line per tap, in turn.
    private static let lines = [
        loc("Coucou ! Ici, c'est chez moi."),
        loc("Bientôt, j'aurai faim, sommeil, et plein d'histoires à te raconter."),
        loc("Touche-moi encore, j'adore ça."),
        loc("Tu reviens demain ? J'aurai une anecdote pour toi."),
    ]

    /// The first line, shown under him on the Yumi tab.
    private func sayFirst() {
        guard remarks.isEmpty else { return }
        remarks = Self.lines
        next = 0
        say(remarks[0])
    }

    private func say(_ text: String) {
        remark = text
        remarkID += 1
    }

    /// After a while on screen, a habit of the hour for a few seconds: coffee in the morning,
    /// water at noon, tea in the evening, a book late. Then back to himself.
    private func habitLater() {
        habitTask?.cancel()
        habitTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 25...45)))
                guard let self, !Task.isCancelled, self.engine.state == .idle else { continue }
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

    private static func isNight(_ date: Date = Date()) -> Bool {
        let hour = Calendar.current.component(.hour, from: date)
        return hour >= 23 || hour < 6
    }
}
