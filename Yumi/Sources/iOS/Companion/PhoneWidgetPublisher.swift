import SwiftUI
import WidgetKit

/// Feeds the widgets: Yumi's state as a `YumiCompanionSnapshot` in the app group, and still
/// pictures of him drawn by the app's own renderer (a widget cannot run it, so the app draws for it).
@MainActor
enum PhoneWidgetPublisher {
    /// The pictures the widgets pick from (`YumiCompanionSnapshot.face`), and how each one looks.
    private static let faces: [(name: String, mood: YumiMood?, state: BotState, lit: Bool, gaze: CGPoint?)] = [
        // Asleep as the home screen shows him: rim lit, so that he stays visible on the dark widget
        ("asleep", nil, .sleeping, true, nil),
        ("sulking", .annoyed, .idle, true, nil),
        ("unwell", .worried, .idle, true, nil),
        // Worried and thinking of his next meal: his eyes down
        ("hungry", .worried, .idle, true, CGPoint(x: 0.2, y: 1)),
        ("happy", .happy, .idle, true, nil),
    ]

    /// What the pictures were drawn with, so that they are drawn again only when his look changes.
    private static let lookKey = "companionWidgetLook"
    /// Raised when the way they are drawn changes, so that the pictures already saved are drawn again.
    private static let drawing = 3
    /// The changes that reload the widgets at once: asleep, level, anecdote read, craving.
    private struct Big: Equatable {
        var asleep: Bool
        var level: Int
        var anecdoteRead: Bool
        var craving: String?
    }

    private static var lastReload: Date?
    private static var lastBig: Big?
    private static var lastSaved: YumiCompanionSnapshot?

    /// Saves what the widgets show, draws the pictures if his look changed, and reloads the widgets
    /// on a big change, or at most once a minute. `force` (going to the background) always reloads.
    static func publish(_ companion: PhoneCompanion, force: Bool = false) {
        let now = Date()
        drawPictures(growth: PhoneCompanion.growth(companion.state.evolution.stage), outfit: companion.outfit)

        let snapshot = snapshot(of: companion, now: now)
        let big = Big(asleep: snapshot.asleep, level: snapshot.level, anecdoteRead: snapshot.anecdoteRead, craving: snapshot.craving)
        var unchanged = lastSaved
        unchanged?.takenAt = now
        let changed = unchanged != snapshot
        if changed || force {
            snapshot.save()
            lastSaved = snapshot
        }
        let isBig = lastBig != nil && lastBig != big
        lastBig = big
        let due = lastReload.map { now.timeIntervalSince($0) >= 60 } ?? true
        guard force || isBig || (changed && due) else { return }
        lastReload = now
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - The snapshot

    private static func snapshot(of companion: PhoneCompanion, now: Date) -> YumiCompanionSnapshot {
        let state = companion.state
        let anecdote = todaysAnecdote(state, catalog: companion.catalog, now: now)
        return YumiCompanionSnapshot(
            takenAt: now,
            needs: state.needs,
            asleep: state.asleep,
            level: state.progress.level,
            xp: state.progress.xp,
            xpNeeded: state.progress.xpNeeded,
            stage: PhoneStageName.of(state.evolution.stage),
            craving: companion.cravingLine,
            streak: state.streak.days,
            coins: state.inventory.coins,
            anecdoteEmoji: anecdote?.emoji,
            anecdoteTitle: anecdote.map { companion.text($0.title) },
            anecdoteRead: anecdote.map { state.readAnecdotes.contains($0.id) } ?? false,
            quizWaiting: companion.pendingQuiz() != nil)
    }

    /// Today's anecdote as the game fixed it, or the one it will pick (the first unread), without
    /// picking it just for the widget.
    private static func todaysAnecdote(_ state: Companion, catalog: Catalog, now: Date) -> Anecdote? {
        if let day = state.anecdoteDay, Calendar.current.isDate(day, inSameDayAs: now),
           let id = state.anecdoteID, let anecdote = catalog.anecdote(id) {
            return anecdote
        }
        return catalog.anecdotes.first { !state.readAnecdotes.contains($0.id) }
    }

    // MARK: - The pictures

    /// Draws his five faces as he looks now, only when his growth or outfit changed or a file is missing.
    private static func drawPictures(growth: YumiGrowth, outfit: YumiOutfit) {
        let accent = IslandAccent.current()
        let key = ["v\(drawing)", growth.rawValue, accent.rawValue, outfit.head?.rawValue ?? "-", outfit.face?.rawValue ?? "-",
                   outfit.neck?.rawValue ?? "-", outfit.rim.map { $0.map { String($0, radix: 16) }.joined(separator: ".") } ?? "-"]
            .joined(separator: "|")
        let urls = faces.map { YumiCompanionSnapshot.pictureURL($0.name) }
        let missing = urls.contains { url in url.map { !FileManager.default.fileExists(atPath: $0.path) } ?? false }
        guard missing || UserDefaults.standard.string(forKey: lookKey) != key else { return }
        for (face, url) in zip(faces, urls) {
            guard let url else { continue }
            let renderer = ImageRenderer(content: StillYumi(mood: face.mood, state: face.state, lit: face.lit, gaze: face.gaze,
                                                            accent: accent, growth: growth, outfit: outfit)
                .frame(width: 240, height: 240))
            renderer.scale = 3
            renderer.isOpaque = false
            if let png = renderer.uiImage?.pngData() { try? png.write(to: url, options: .atomic) }
        }
        UserDefaults.standard.set(key, forKey: lookKey)
    }
}

/// One still picture of Yumi: the engine is run for a moment so that the mood and the light have
/// settled, then drawn once.
private struct StillYumi: View {
    let mood: YumiMood?
    let state: BotState
    let lit: Bool
    let gaze: CGPoint?
    let accent: IslandAccent
    let growth: YumiGrowth
    let outfit: YumiOutfit
    /// How far into his gesture the picture is taken, in seconds.
    var moment: Double = 3

    var body: some View {
        Canvas { context, size in
            let engine = BotEngine()
            // No costume of the Mac: the companion's pieces come through the outfit
            engine.setLook(accent: accent, costume: .none)
            engine.setGrowth(growth)
            engine.setOutfit(outfit)
            engine.setState(state, force: true)
            engine.setLit(lit)
            engine.setMood(mood)
            if let gaze { engine.setGaze(gaze) }
            // He fills the picture: a widget shows him small enough as it is
            let full = CGRect(origin: .zero, size: size).insetBy(dx: size.width * 0.07, dy: size.height * 0.1)
                .offsetBy(dx: 0, dy: size.height * 0.04)
            // Whatever his growth, he fills it the same: the renderer scales the whole of him by
            // `growth.shape.scale` around his base, so the frame is scaled by the inverse around
            // the same point. His base stays where the child's is, and the room above his head
            // (sprout, antenna, star crown, head costumes) is the child's room.
            let frame = Self.frame(full, growth: growth)
            let start = Date()
            for step in 0...Int(moment * 30) { engine.advance(to: start.addingTimeInterval(Double(step) / 30)) }
            engine.draw(context: context, frame: frame)
        }
    }

    /// `full` grown by 1 / `growth.shape.scale` around Yumi's base, which the renderer puts at
    /// (50, 76) of its 100 × 84 box, the box centred on the frame (BotEngine.draw, no particles).
    static func frame(_ full: CGRect, growth: YumiGrowth) -> CGRect {
        let k = 1 / growth.shape.scale
        guard k != 1 else { return full }
        let unit = BotEngine.unit(for: full)
        let base = CGPoint(x: full.midX, y: full.midY + 34 * unit)
        let size = CGSize(width: full.width * k, height: full.height * k)
        return CGRect(x: base.x - size.width / 2, y: base.y - 34 * unit * k - size.height / 2,
                      width: size.width, height: size.height)
    }
}
