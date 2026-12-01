import SwiftUI
import WidgetKit

@main
struct YumiWidgets: WidgetBundle {
    var body: some Widget {
        YumiCompanionWidget()
        YumiAnecdoteWidget()
    }
}

// MARK: - Timeline

/// Yumi at one moment: the snapshot the app left, his needs projected to that moment.
struct CompanionEntry: TimelineEntry {
    let date: Date
    /// Nothing yet: the app never ran.
    let snapshot: YumiCompanionSnapshot?
    let needs: Needs
    let asleep: Bool

    var face: String { YumiCompanionSnapshot.face(for: needs, asleep: asleep) }

    /// The need that matters most now.
    var lowest: Need { Need.allCases.min { needs[$0] < needs[$1] } ?? .mood }

    /// What he says first: asleep, a need gone very low, his craving, a low need, or all is well.
    var urgentLine: String {
        guard let snapshot else { return loc("Ouvre l'app pour retrouver Yumi") }
        if asleep { return loc("Je dors…") }
        let low = needs.low.first
        if let low, needs[low] < WidgetNeed.criticalBelow { return WidgetNeed.line(low) }
        if let craving = snapshot.craving { return craving }
        if let low { return WidgetNeed.line(low) }
        return loc("Tout va bien !")
    }

    static let placeholder = CompanionEntry(date: Date(), snapshot: nil, needs: Needs(), asleep: false)
}

struct CompanionProvider: TimelineProvider {
    /// One entry every half hour, for eight hours from the snapshot.
    static let step: TimeInterval = 30 * 60
    static let span: TimeInterval = 8 * 3600

    func placeholder(in context: Context) -> CompanionEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (CompanionEntry) -> Void) {
        completion(Self.entry(at: Date(), from: YumiCompanionSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CompanionEntry>) -> Void) {
        let now = Date()
        guard let snapshot = YumiCompanionSnapshot.load() else {
            // The app reloads the widgets as soon as it writes; look again later in case
            completion(Timeline(entries: [.placeholder], policy: .after(now.addingTimeInterval(3600))))
            return
        }
        let end = snapshot.takenAt.addingTimeInterval(Self.span)
        var dates = [now]
        var next = snapshot.takenAt.addingTimeInterval(Self.step)
        while next < end {
            if next > now { dates.append(next) }
            next = next.addingTimeInterval(Self.step)
        }
        completion(Timeline(entries: dates.map { Self.entry(at: $0, from: snapshot) }, policy: .atEnd))
    }

    static func entry(at date: Date, from snapshot: YumiCompanionSnapshot?) -> CompanionEntry {
        guard let snapshot else { return CompanionEntry(date: date, snapshot: nil, needs: Needs(), asleep: false) }
        return CompanionEntry(date: date, snapshot: snapshot, needs: snapshot.needs(at: date), asleep: snapshot.asleep(at: date))
    }
}

// MARK: - The colours of the app

enum WidgetInk {
    static func hex(_ value: UInt32) -> Color {
        Color(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }
    static let blue = hex(0x5B8CFF)
    static let violet = hex(0x8B6CFF)
    static let pink = hex(0xF58AD9)
    static let amber = hex(0xFFB547)
    static let mint = hex(0x3DDC97)
    static let coral = hex(0xFF8A7A)
    static let refuse = hex(0xFF453A)
    static let night = hex(0x0E0F26)
    static let gray = hex(0x8E8E93)
    static let soft = hex(0xB9BCC8)

    /// The dark ground of every widget.
    static let ground = LinearGradient(colors: [night, .black], startPoint: .top, endPoint: .bottom)
}

/// Each need as the home screen of the app shows it.
enum WidgetNeed {
    /// Below this, a need speaks louder than his craving.
    static let criticalBelow: Double = 15

    static func title(_ need: Need) -> String {
        switch need {
        case .hunger: loc("Faim")
        case .sleep: loc("Sommeil")
        case .hygiene: loc("Propreté")
        case .mood: loc("Humeur")
        case .health: loc("Santé")
        }
    }

    static func symbol(_ need: Need) -> String {
        switch need {
        case .hunger: "fork.knife"
        case .sleep: "moon.zzz.fill"
        case .hygiene: "drop.fill"
        case .mood: "heart.fill"
        case .health: "cross.case.fill"
        }
    }

    static func color(_ need: Need) -> Color {
        switch need {
        case .hunger: WidgetInk.amber
        case .sleep: WidgetInk.blue
        case .hygiene: WidgetInk.mint
        case .mood: WidgetInk.pink
        case .health: WidgetInk.coral
        }
    }

    static func line(_ need: Need) -> String {
        switch need {
        case .hunger: loc("J'ai faim…")
        case .sleep: loc("Je tombe de sommeil…")
        case .hygiene: loc("Un bain, vite !")
        case .mood: loc("Je m'ennuie un peu…")
        case .health: loc("Je ne me sens pas bien…")
        }
    }
}

// MARK: - Yumi's picture

/// Yumi as the app drew him for that face, or, before the app ever drew him, the plain badge.
struct CompanionPicture: View {
    var face: String
    var size: CGFloat

    /// That face, or the happy one if it is missing.
    private var image: UIImage? {
        for name in [face, "happy"] {
            if let url = YumiCompanionSnapshot.pictureURL(name), let image = UIImage(contentsOfFile: url.path) { return image }
        }
        return nil
    }

    var body: some View {
        if let image {
            Image(uiImage: image).resizable()
                // His own colours, even on a tinted or clear home screen
                .widgetAccentedRenderingMode(.fullColor)
                .scaledToFit().frame(width: size, height: size)
                .accessibilityLabel(Text("Yumi"))
        } else {
            YumiBadge(size: size * 0.7).frame(width: size, height: size)
        }
    }
}

/// Yumi, small: the same dome, eyes and rim as the character, as plain shapes. Only shown until
/// the app has drawn his pictures.
struct YumiBadge: View {
    var size: CGFloat

    var body: some View {
        let dome = UnevenRoundedRectangle(topLeadingRadius: size * 0.5, bottomLeadingRadius: size * 0.18,
                                          bottomTrailingRadius: size * 0.18, topTrailingRadius: size * 0.5)
        ZStack {
            dome.fill(.black)
                .overlay(dome.strokeBorder(LinearGradient(colors: [WidgetInk.blue, WidgetInk.pink],
                                                          startPoint: .leading, endPoint: .trailing), lineWidth: size * 0.06))
            HStack(spacing: size * 0.12) { eye; eye }.offset(y: size * 0.04)
        }
        .frame(width: size, height: size * 0.82)
        .accessibilityHidden(true)
    }

    private var eye: some View {
        Ellipse().fill(.white).frame(width: size * 0.2, height: size * 0.24)
            .overlay(Circle().fill(.black).frame(width: size * 0.1).offset(x: size * 0.015, y: size * 0.02))
    }
}

/// « Niv. 4 »
func levelText(_ level: Int) -> String { loc("Niv. \(level)") }

/// « 40 % » in French, « 40% » in English: a need read aloud.
func percentText(_ value: Double) -> String {
    (value / 100).formatted(.percent.precision(.fractionLength(0)).locale(AppLanguage.locale))
}
