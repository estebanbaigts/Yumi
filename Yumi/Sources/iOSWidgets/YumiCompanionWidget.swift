import SwiftUI
import WidgetKit

/// Yumi's mood on the home screen and the Lock Screen: his face, what he needs most, his level.
struct YumiCompanionWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YumiCompanion", provider: CompanionProvider()) { entry in
            CompanionWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetInk.ground }
        }
        .configurationDisplayName(loc("Yumi"))
        .description(loc("Comment va Yumi : son humeur, ses besoins, son niveau."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct CompanionWidgetView: View {
    let entry: CompanionEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemMedium: CompanionMedium(entry: entry)
        case .accessoryCircular: CompanionCircular(entry: entry)
        case .accessoryRectangular: CompanionRectangular(entry: entry)
        case .accessoryInline: Text(entry.urgentLine)
        default: CompanionSmall(entry: entry)
        }
    }
}

// MARK: - Home screen

private struct CompanionSmall: View {
    let entry: CompanionEntry

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                if let snapshot = entry.snapshot {
                    Text(levelText(snapshot.level)).font(.system(size: 12, weight: .semibold)).foregroundStyle(WidgetInk.violet)
                }
                Spacer(minLength: 0)
                if let snapshot = entry.snapshot, snapshot.streak > 1 {
                    StreakBadge(days: snapshot.streak)
                }
            }
            CompanionPicture(face: entry.face, size: 78)
            Spacer(minLength: 0)
            Text(entry.urgentLine)
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
        }
    }
}

private struct CompanionMedium: View {
    let entry: CompanionEntry

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 6) {
                CompanionPicture(face: entry.face, size: 96)
                Text(entry.urgentLine)
                    .font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.white)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
            }
            .frame(width: 112)
            if let snapshot = entry.snapshot {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(verbatim: "\(snapshot.stage) · \(levelText(snapshot.level))")
                            .font(.system(size: 12, weight: .semibold)).foregroundStyle(WidgetInk.violet).lineLimit(1)
                        Spacer(minLength: 0)
                        if snapshot.streak > 1 { StreakBadge(days: snapshot.streak) }
                    }
                    ForEach(Need.allCases, id: \.self) { need in
                        NeedBar(need: need, value: entry.needs[need])
                    }
                    Spacer(minLength: 0)
                    AnecdoteLine(snapshot: snapshot, date: entry.date)
                }
            } else {
                Text(loc("Ouvre l'app pour retrouver Yumi"))
                    .font(.system(size: 14, weight: .medium)).foregroundStyle(WidgetInk.soft)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// « Faim ▬▬▬▬── »: the label, then the bar, red once the need is low.
private struct NeedBar: View {
    let need: Need
    let value: Double

    var body: some View {
        HStack(spacing: 6) {
            Text(WidgetNeed.title(need)).font(.system(size: 10, weight: .medium)).foregroundStyle(WidgetInk.soft)
                .lineLimit(1).frame(width: 54, alignment: .leading)
            GeometryReader { box in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.12))
                    Capsule().fill(value < Needs.lowBelow ? WidgetInk.refuse : WidgetNeed.color(need))
                        .frame(width: max(4, box.size.width * value / 100))
                }
            }
            .frame(height: 6)
        }
        .frame(height: 11)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(WidgetNeed.title(need)) \(percentText(value))"))
    }
}

/// The days in a row he was visited.
struct StreakBadge: View {
    let days: Int

    var body: some View {
        Label { Text(verbatim: "\(days)") } icon: { Image(systemName: "flame.fill") }
            .font(.system(size: 11, weight: .semibold)).foregroundStyle(WidgetInk.amber)
            .labelStyle(.titleAndIcon)
            .accessibilityLabel(Text(loc("\(days) jours de suite")))
    }
}

/// Today's anecdote in one line, or yesterday's quiz still waiting.
struct AnecdoteLine: View {
    let snapshot: YumiCompanionSnapshot
    let date: Date

    var body: some View {
        if !snapshot.isToday(date) {
            HStack(spacing: 4) {
                Text(loc("Une nouvelle anecdote t'attend"))
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                Spacer(minLength: 0)
                AnecdoteTag(read: false)
            }
        } else if snapshot.quizWaiting {
            Label(loc("Le quiz d'hier t'attend"), systemImage: "questionmark.bubble.fill")
                .font(.system(size: 11, weight: .semibold)).foregroundStyle(WidgetInk.pink).lineLimit(1)
        } else if let title = snapshot.anecdoteTitle {
            HStack(spacing: 4) {
                Text(verbatim: "\(snapshot.anecdoteEmoji ?? "💡") \(title)")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                Spacer(minLength: 0)
                AnecdoteTag(read: snapshot.anecdoteRead)
            }
        }
    }
}

extension YumiCompanionSnapshot {
    /// The anecdote of the snapshot is still today's: past midnight, a new one waits in the app.
    func isToday(_ date: Date) -> Bool { Calendar.current.isDate(takenAt, inSameDayAs: date) }
}

/// « Lue ✓ » or « Nouvelle ! »
struct AnecdoteTag: View {
    let read: Bool

    var body: some View {
        Text(read ? loc("Lue ✓") : loc("Nouvelle !"))
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(read ? WidgetInk.mint : WidgetInk.amber)
            .fixedSize()
    }
}

// MARK: - Lock Screen

private struct CompanionCircular: View {
    let entry: CompanionEntry

    var body: some View {
        let need = entry.lowest
        Gauge(value: entry.needs[need], in: 0...100) {
            Image(systemName: WidgetNeed.symbol(need))
        } currentValueLabel: {
            Image(systemName: entry.asleep ? "moon.zzz.fill" : WidgetNeed.symbol(need))
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
        .accessibilityLabel(Text(verbatim: "\(WidgetNeed.title(need)) \(percentText(entry.needs[need]))"))
    }
}

private struct CompanionRectangular: View {
    let entry: CompanionEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let snapshot = entry.snapshot {
                Text(verbatim: "\(snapshot.stage) · \(levelText(snapshot.level))")
                    .font(.headline).widgetAccentable().lineLimit(1)
            } else {
                Text(loc("Yumi")).font(.headline).widgetAccentable()
            }
            Text(entry.urgentLine).font(.body).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
