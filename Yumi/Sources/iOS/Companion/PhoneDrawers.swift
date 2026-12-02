import SwiftUI

/// The drawers of the home screen's buttons.
enum PhoneDrawer: String, Identifiable {
    case food, hug, care, sleep
    var id: String { rawValue }
}

struct PhoneDrawerView: View {
    let drawer: PhoneDrawer
    let game: PhoneCompanion

    var body: some View {
        NavigationStack {
            ScrollView {
                switch drawer {
                case .food: PhoneFoodDrawer(game: game)
                case .hug: PhoneHugDrawer(game: game)
                case .care: PhoneCareDrawer(game: game)
                case .sleep: PhoneSleepDrawer(game: game)
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var title: String {
        switch drawer {
        case .food: loc("Manger")
        case .hug: loc("Câlin")
        case .care: loc("Soins")
        case .sleep: loc("Dodo")
        }
    }
}

private let grid = [GridItem(.adaptive(minimum: u(74)), spacing: u(8))]

/// A tile of a drawer: an emoji, a name, a line under it; dimmed when locked.
private struct PhoneTile: View {
    let emoji: String
    let name: String
    var detail: String?
    var corner: String?
    var locked = false
    var highlighted = false

    var body: some View {
        VStack(spacing: u(3)) {
            Text(emoji).font(.system(size: u(26)))
            Text(name).font(.system(size: u(11), weight: .semibold)).lineLimit(2).multilineTextAlignment(.center)
                .minimumScaleFactor(0.85)
            if let detail { Text(detail).font(.system(size: u(10), weight: .medium)).foregroundStyle(PhoneTheme.soft).monospacedDigit() }
        }
        .frame(maxWidth: .infinity, minHeight: u(92))
        .padding(.horizontal, u(4))
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: u(14), style: .continuous))
        .overlay {
            if highlighted { RoundedRectangle(cornerRadius: u(14), style: .continuous).strokeBorder(PhoneTheme.amber, lineWidth: 1.5) }
        }
        .overlay(alignment: .topTrailing) {
            if let corner { Text(corner).font(.system(size: u(11))).padding(u(5)) }
        }
        .opacity(locked ? 0.45 : 1)
    }
}

// MARK: - Food

private struct PhoneFoodDrawer: View {
    let game: PhoneCompanion
    @State private var shop = false
    @Environment(\.dismiss) private var dismiss

    private var state: Companion { game.state }
    private var mine: [Food] { game.catalog.foods.filter { (state.inventory.foods[$0.id] ?? 0) > 0 } }

    var body: some View {
        VStack(alignment: .leading, spacing: u(12)) {
            Picker("", selection: $shop) {
                Text(loc("Mes plats")).tag(false)
                Text(loc("Boutique · 🪙 \(state.inventory.coins)")).tag(true)
            }
            .pickerStyle(.segmented)
            if let craving = game.cravingLine {
                Label(craving, systemImage: "sparkles").font(.system(size: u(12), weight: .semibold)).foregroundStyle(PhoneTheme.amber)
            }
            if shop { shopGrid } else { mineGrid }
            legend
        }
        .padding(u(14))
    }

    @ViewBuilder private var mineGrid: some View {
        if mine.isEmpty {
            Text(loc("Le placard est vide. Passe à la boutique !"))
                .font(.callout).foregroundStyle(PhoneTheme.soft).frame(maxWidth: .infinity).padding(.vertical, u(20))
        } else {
            LazyVGrid(columns: grid, spacing: u(8)) {
                ForEach(mine) { food in
                    Button {
                        game.feed(food)
                        dismiss()
                    } label: {
                        PhoneTile(emoji: food.emoji, name: game.text(food.name), detail: "× \(state.inventory.foods[food.id] ?? 0)",
                                  corner: tasteMark(food), highlighted: wanted(food))
                    }
                    .buttonStyle(PhonePressStyle())
                }
            }
        }
    }

    private var shopGrid: some View {
        LazyVGrid(columns: grid, spacing: u(8)) {
            ForEach(game.catalog.foods.sorted { ($0.level, $0.price) < ($1.level, $1.price) }) { food in
                let locked = food.level > state.progress.level
                Button { game.buy(food) } label: {
                    PhoneTile(emoji: food.emoji, name: game.text(food.name),
                              detail: locked ? loc("Niv. \(food.level)") : "🪙 \(food.price)",
                              corner: tasteMark(food), locked: locked, highlighted: !locked && wanted(food))
                }
                .buttonStyle(PhonePressStyle())
                .disabled(locked)
            }
        }
    }

    private var legend: some View {
        Text(loc("❤️ adore · 🙂 aime · 😖 déteste · ❓ jamais goûté"))
            .font(.system(size: u(10))).foregroundStyle(PhoneTheme.soft)
            .frame(maxWidth: .infinity)
    }

    private func tasteMark(_ food: Food) -> String {
        switch state.tastes[food.id] {
        case .loves: "❤️"
        case .likes: "🙂"
        case .dislikes: "😖"
        case nil: "❓"
        }
    }

    private func wanted(_ food: Food) -> Bool { state.craving == .flavor(food.flavor) }
}

// MARK: - Hugs

private struct PhoneHugDrawer: View {
    let game: PhoneCompanion
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        LazyVGrid(columns: grid, spacing: u(8)) {
            ForEach(game.catalog.hugs.sorted { $0.level < $1.level }) { hug in
                let locked = hug.level > game.state.progress.level
                Button {
                    game.hug(hug)
                    if !locked { dismiss() }
                } label: {
                    PhoneTile(emoji: hug.emoji, name: game.text(hug.name), detail: locked ? loc("Niv. \(hug.level)") : nil,
                              corner: locked ? "🔒" : nil, locked: locked, highlighted: !locked && game.state.craving == .hug)
                }
                .buttonStyle(PhonePressStyle())
            }
        }
        .padding(u(14))
    }
}

// MARK: - Care

private struct PhoneCareDrawer: View {
    let game: PhoneCompanion
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        LazyVGrid(columns: grid, spacing: u(8)) {
            ForEach(Care.allCases, id: \.self) { care in
                Button {
                    game.care(care)
                    dismiss()
                } label: {
                    PhoneTile(emoji: emoji(care), name: name(care), detail: effect(care),
                              highlighted: care == .bath && game.state.craving == .bath)
                }
                .buttonStyle(PhonePressStyle())
            }
        }
        .padding(u(14))
    }

    private func emoji(_ care: Care) -> String {
        switch care {
        case .bath: "🛁"
        case .brush: "🪥"
        case .bandage: "🩹"
        case .medicine: "💊"
        case .hair: "💇"
        case .tissue: "🤧"
        case .lotion: "🧴"
        case .thermometer: "🌡️"
        }
    }

    private func name(_ care: Care) -> String {
        switch care {
        case .bath: loc("Bain")
        case .brush: loc("Brosse à dents")
        case .bandage: loc("Pansement")
        case .medicine: loc("Médicament")
        case .hair: loc("Coiffure")
        case .tissue: loc("Mouchoir")
        case .lotion: loc("Crème douce")
        case .thermometer: loc("Thermomètre")
        }
    }

    private func effect(_ care: Care) -> String {
        switch care {
        case .bath: loc("Propreté +60")
        case .brush: loc("Propreté +20")
        case .bandage: loc("Santé +10")
        case .medicine: loc("Santé +30")
        case .hair: loc("Propreté +10 · Humeur +6")
        case .tissue: loc("Santé +6 · Propreté +8")
        case .lotion: loc("Propreté +15 · Humeur +4")
        case .thermometer: loc("Vérifie s'il va bien")
        }
    }
}

// MARK: - Sleep

/// Bedtime: a lullaby, a story or the night light.
private struct PhoneSleepDrawer: View {
    let game: PhoneCompanion
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: u(8)) {
            ForEach(PhoneSleepMode.allCases) { mode in
                Button {
                    game.sleep(mode)
                    dismiss()
                } label: {
                    HStack(spacing: u(12)) {
                        Text(mode.emoji).font(.system(size: u(26)))
                            .frame(width: u(46), height: u(46))
                            .background(PhoneTheme.blue.opacity(0.18), in: RoundedRectangle(cornerRadius: u(12), style: .continuous))
                        VStack(alignment: .leading, spacing: u(2)) {
                            Text(mode.title).font(.system(size: u(14), weight: .semibold))
                            Text(mode.detail).font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft)
                        }
                        Spacer()
                    }
                    .padding(u(10))
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: u(14), style: .continuous))
                }
                .buttonStyle(PhonePressStyle())
                .disabled(game.fallingAsleep)
            }
        }
        .padding(u(14))
    }
}
