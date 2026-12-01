import SwiftUI

/// The Garde-robe tab: Yumi wearing his outfit, and the pieces of each slot, each one worn by a
/// little Yumi of its own (screen 5 of `design/refonte-ile/compagnon/05-garde-robe.html`).
struct PhoneWardrobeView: View {
    let phone: Phone
    @State private var slot: OutfitSlot = .head
    @State private var buying: WardrobeItem?

    private var game: PhoneCompanion { phone.companion }
    private var state: Companion { game.state }

    /// The slots shown; the body comes once it has pieces.
    static let slots: [OutfitSlot] = [.rim, .head, .face, .neck]

    var body: some View {
        ZStack(alignment: .top) {
            PhoneTheme.background
            ScrollView {
                VStack(alignment: .leading, spacing: u(12)) {
                    header
                    preview
                    chips
                    grid
                }
                .padding(.horizontal, u(14))
                .padding(.bottom, u(20))
            }
            .scrollIndicators(.hidden)
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: u(16))
                    Color.black
                }
            }
            if let toast = game.toast {
                PhoneToastView(toast: toast).id(toast.id)
            }
        }
        .alert(loc("Acheter cette pièce ?"), isPresented: Binding(get: { buying != nil }, set: { if !$0 { buying = nil } }),
               presenting: buying) { item in
            Button(loc("Acheter · 🪙 \(item.price ?? 0)")) { game.buy(item) }
            Button(loc("Annuler"), role: .cancel) {}
        } message: { item in
            Text(loc("\(game.text(item.name)), pour \(item.price ?? 0) pièces. Il t'en restera \(state.inventory.coins - (item.price ?? 0))."))
        }
    }

    private var header: some View {
        HStack {
            Text(loc("Garde-robe")).font(.system(size: u(24), weight: .bold))
            Spacer()
            PhonePill(text: "🪙 \(state.inventory.coins)", label: loc("\(state.inventory.coins) pièces"))
        }
        .padding(.top, u(2))
    }

    // MARK: Him

    private var preview: some View {
        let owned = game.catalog.wardrobe.filter(game.owns).count
        return VStack(spacing: u(8)) {
            PhoneMiniYumi(state: state.asleep ? .sleeping : .idle, growth: PhoneCompanion.growth(state.evolution.stage),
                          outfit: game.outfit, mirror: phone.character)
                .frame(width: u(150), height: u(150))
            Text(phone.character.remark.isEmpty ? loc("Habille-moi ! Je suis prêt pour un défilé.") : phone.character.remark)
                .font(.callout).multilineTextAlignment(.center)
                .padding(.horizontal, u(14)).padding(.vertical, u(8))
                .background(.white.opacity(0.08), in: Capsule())
                .id(phone.character.remarkID)
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            HStack(spacing: u(8)) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(owned) / \(game.catalog.wardrobe.count)").font(.system(size: u(16), weight: .heavy, design: .rounded))
                        .monospacedDigit()
                    Text(loc("dans ta collection")).font(.system(size: u(10))).foregroundStyle(PhoneTheme.soft)
                }
                .accessibilityElement(children: .combine)
                Spacer()
                Button { game.takeOffAll() } label: {
                    Label(loc("Tout enlever"), systemImage: "arrow.counterclockwise")
                        .font(.system(size: u(12), weight: .semibold))
                        .padding(.horizontal, u(12)).frame(height: u(32))
                        .background(.white.opacity(0.08), in: Capsule())
                }
                .buttonStyle(PhonePressStyle())
                .disabled(state.inventory.outfit.isEmpty)
                .opacity(state.inventory.outfit.isEmpty ? 0.45 : 1)
            }
        }
        .frame(maxWidth: .infinity)
        .phoneTile(PhoneTheme.violet)
        .animation(.spring(duration: 0.35), value: phone.character.remarkID)
    }

    // MARK: Pieces

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: u(6)) {
                ForEach(Self.slots, id: \.self) { item in
                    Button { slot = item } label: {
                        HStack(spacing: u(4)) {
                            Text(Self.emoji(item))
                            Text(Self.title(item)).font(.system(size: u(12), weight: .semibold))
                        }
                        .padding(.horizontal, u(11)).frame(height: u(30))
                        .background(slot == item ? AnyShapeStyle(PhoneTheme.violet) : AnyShapeStyle(.white.opacity(0.08)), in: Capsule())
                    }
                    .buttonStyle(PhonePressStyle())
                    .accessibilityAddTraits(slot == item ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder private var grid: some View {
        let items = game.catalog.wardrobe.filter { $0.slot == slot }
            .sorted { (Rarity.allCases.firstIndex(of: $0.rarity) ?? 0, $0.level, $0.price ?? .max)
                < (Rarity.allCases.firstIndex(of: $1.rarity) ?? 0, $1.level, $1.price ?? .max) }
        if items.isEmpty {
            Text(loc("Rien ici pour l'instant. Ça arrive !"))
                .font(.callout).foregroundStyle(PhoneTheme.soft).frame(maxWidth: .infinity).padding(.vertical, u(20))
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: u(80)), spacing: u(8))], spacing: u(8)) {
                ForEach(items) { item in
                    Button { tap(item) } label: { PhoneWardrobeTile(game: game, item: item) }
                        .buttonStyle(PhonePressStyle())
                }
            }
            Text(loc("Touche une pièce pour l'enfiler, encore une fois pour l'enlever."))
                .font(.system(size: u(10))).foregroundStyle(PhoneTheme.soft).frame(maxWidth: .infinity)
        }
    }

    private func tap(_ item: WardrobeItem) {
        if game.wears(item) {
            game.takeOff(item.slot)
        } else if game.owns(item) {
            game.wear(item)
        } else if let price = item.price, item.level <= state.progress.level {
            if state.inventory.coins >= price { buying = item } else { game.missing(price - state.inventory.coins) }
        } else {
            game.explain(item)
        }
    }

    static func title(_ slot: OutfitSlot) -> String {
        switch slot {
        case .rim: loc("Contours")
        case .head: loc("Tête")
        case .face: loc("Visage")
        case .neck: loc("Cou")
        case .body: loc("Corps")
        }
    }

    static func emoji(_ slot: OutfitSlot) -> String {
        switch slot {
        case .rim: "🎨"
        case .head: "🎩"
        case .face: "👓"
        case .neck: "🧣"
        case .body: "👕"
        }
    }
}

/// A piece: a little Yumi wearing it alone, its name, its rarity and whether it is his.
private struct PhoneWardrobeTile: View {
    let game: PhoneCompanion
    let item: WardrobeItem

    private var state: Companion { game.state }
    private var worn: Bool { game.wears(item) }
    private var owned: Bool { game.owns(item) }
    private var locked: Bool { !owned && item.level > state.progress.level }

    var body: some View {
        VStack(spacing: u(3)) {
            // Still: a whole grid of them stays light
            PhoneMiniYumi(state: .idle, growth: PhoneCompanion.growth(state.evolution.stage),
                          outfit: PhoneCompanion.outfit(of: [item]), paused: true)
                .frame(width: u(62), height: u(62))
            Text(game.text(item.name))
                .font(.system(size: u(11), weight: .semibold)).lineLimit(2).multilineTextAlignment(.center)
                .minimumScaleFactor(0.85)
            Text(Self.rarity(item.rarity)).font(.system(size: u(9), weight: .bold)).textCase(.uppercase)
                .foregroundStyle(Self.color(item.rarity))
            status
        }
        .frame(maxWidth: .infinity, minHeight: u(132))
        .padding(.horizontal, u(4)).padding(.vertical, u(6))
        .background(Self.color(item.rarity).opacity(worn ? 0.18 : 0.06),
                    in: RoundedRectangle(cornerRadius: u(14), style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: u(14), style: .continuous)
                .strokeBorder(Self.color(item.rarity).opacity(worn ? 0.9 : 0.25), lineWidth: worn ? 1.5 : 1)
        }
        .opacity(locked ? 0.45 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(game.text(item.name)), \(Self.rarity(item.rarity)), \(statusText)"))
    }

    private var status: some View {
        Text(statusText)
            .font(.system(size: u(10), weight: .bold)).monospacedDigit()
            .foregroundStyle(worn ? .black : .white)
            .padding(.horizontal, u(8)).frame(height: u(20))
            .background(worn ? AnyShapeStyle(PhoneTheme.mint) : AnyShapeStyle(.white.opacity(0.1)), in: Capsule())
    }

    private var statusText: String {
        if worn { return loc("Porté ✓") }
        if owned { return loc("À toi") }
        if locked { return loc("Niv. \(item.level)") }
        if let price = item.price { return "🪙 \(price)" }
        return loc("Récompense")
    }

    static func rarity(_ rarity: Rarity) -> String {
        switch rarity {
        case .common: loc("Commun")
        case .rare: loc("Rare")
        case .epic: loc("Épique")
        case .legendary: loc("Légendaire")
        }
    }

    static func color(_ rarity: Rarity) -> Color {
        switch rarity {
        case .common: YumiRGB(hex: 0xA9AFC4).color
        case .rare: YumiRGB(hex: 0x6E9BFF).color
        case .epic: YumiRGB(hex: 0xBE94FF).color
        case .legendary: PhoneTheme.amber
        }
    }
}
