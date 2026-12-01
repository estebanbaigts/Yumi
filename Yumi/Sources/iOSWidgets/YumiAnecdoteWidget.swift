import SwiftUI
import WidgetKit

/// The anecdote of the day on the home screen: its emoji, its title, whether it was read, and
/// Yumi next to it.
struct YumiAnecdoteWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YumiAnecdote", provider: CompanionProvider()) { entry in
            AnecdoteWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetInk.ground }
        }
        .configurationDisplayName(loc("Anecdote du jour"))
        .description(loc("L'anecdote que Yumi a choisie pour toi aujourd'hui."))
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct AnecdoteWidgetView: View {
    let entry: CompanionEntry
    @Environment(\.widgetFamily) private var family

    /// Today's anecdote, if the app told it today.
    private var today: (emoji: String, title: String, read: Bool)? {
        guard let snapshot = entry.snapshot, snapshot.isToday(entry.date), let title = snapshot.anecdoteTitle else { return nil }
        return (snapshot.anecdoteEmoji ?? "💡", title, snapshot.anecdoteRead)
    }

    /// What shows when there is no anecdote of today to tell.
    private var waiting: String {
        entry.snapshot == nil ? loc("Ouvre l'app pour retrouver Yumi") : loc("Une nouvelle anecdote t'attend")
    }

    var body: some View {
        if family == .systemMedium {
            HStack(spacing: 14) {
                CompanionPicture(face: entry.face, size: 92)
                VStack(alignment: .leading, spacing: 6) {
                    header
                    if let today {
                        Text(verbatim: "\(today.emoji) \(today.title)")
                            .font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                            .lineLimit(3).minimumScaleFactor(0.85)
                    } else {
                        Text(waiting).font(.system(size: 15, weight: .medium)).foregroundStyle(WidgetInk.soft).lineLimit(3)
                    }
                    Spacer(minLength: 0)
                    if let snapshot = entry.snapshot, snapshot.quizWaiting, snapshot.isToday(entry.date) {
                        Label(loc("Le quiz d'hier t'attend"), systemImage: "questionmark.bubble.fill")
                            .font(.system(size: 11, weight: .semibold)).foregroundStyle(WidgetInk.pink).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Text(today?.emoji ?? "💡").font(.system(size: 30))
                    Spacer(minLength: 0)
                    CompanionPicture(face: entry.face, size: 44)
                }
                Spacer(minLength: 0)
                if let today {
                    Text(today.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .lineLimit(3).minimumScaleFactor(0.85)
                } else {
                    Text(waiting).font(.system(size: 13, weight: .medium)).foregroundStyle(WidgetInk.soft).lineLimit(3)
                }
                if entry.snapshot != nil { AnecdoteTag(read: today?.read ?? false) }
            }
        }
    }

    private var header: some View {
        HStack {
            Text(loc("Anecdote du jour")).font(.system(size: 12, weight: .semibold)).foregroundStyle(WidgetInk.blue)
            Spacer(minLength: 0)
            if entry.snapshot != nil { AnecdoteTag(read: today?.read ?? false) }
        }
    }
}
