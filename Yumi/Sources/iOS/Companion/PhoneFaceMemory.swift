import SwiftUI

/// « Memory des grimaces »: twelve cards face down, six of Yumi's faces twice. Two cards turned
/// at a time; a pair found stays up. The fewer the moves, the better the score: six moves (no
/// mistake at all) give 100. `finish` gets the score once, when the last pair is found and the
/// player closes the end screen; never if the player quits before.
struct PhoneFaceMemory: View {
    let game: PhoneCompanion
    let finish: (Int) -> Void

    init(game: PhoneCompanion, finish: @escaping (Int) -> Void) {
        self.game = game
        self.finish = finish
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Phase { case rules, playing, over }

    @State private var phase: Phase = .rules
    @State private var cards: [PhoneMemoryCard] = []
    /// The cards turned and not matched yet (at most two).
    @State private var turned: [Int] = []
    @State private var moves = 0
    @State private var started = Date()
    @State private var ended: Date?
    /// While two different faces are shown, before they turn back.
    @State private var waiting = false
    @State private var finished = false

    /// The score: 100 for six moves, six points less for each move more, never below 10.
    static func score(moves: Int) -> Int {
        max(10, min(100, 100 - (moves - PhoneMemoryFace.allCases.count) * 6))
    }

    private var score: Int { Self.score(moves: moves) }
    private var found: Int { cards.filter(\.matched).count / 2 }
    private var growth: YumiGrowth { PhoneCompanion.growth(game.state.evolution.stage) }

    var body: some View {
        ZStack {
            YumiRGB(hex: 0x07080D).color.ignoresSafeArea()
            VStack(spacing: u(12)) {
                top
                switch phase {
                case .rules: rules
                case .playing, .over: board
                }
            }
            .padding(.horizontal, u(12))
            .padding(.bottom, u(10))
            if phase == .over { end.transition(.opacity.combined(with: .scale(scale: 0.94))) }
        }
        .animation(.easeOut(duration: 0.3), value: phase)
        .preferredColorScheme(.dark)
    }

    // MARK: Top

    private var top: some View {
        HStack(spacing: u(8)) {
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.system(size: u(13), weight: .bold))
                    .frame(width: u(34), height: u(34))
                    .background(.white.opacity(0.1), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(loc("Quitter la partie")))
            Spacer()
            if phase != .rules {
                stat(loc("Coups"), "\(moves)")
                TimelineView(.periodic(from: started, by: 1)) { timeline in
                    stat(loc("Temps"), Self.clock((ended ?? timeline.date).timeIntervalSince(started)))
                }
                stat(loc("Paires"), "\(found) / \(PhoneMemoryFace.allCases.count)")
            }
            Spacer()
            Color.clear.frame(width: u(34), height: u(34))
        }
        .padding(.top, u(6))
    }

    private func stat(_ title: String, _ value: String) -> some View {
        // The title above the value: three of them fit beside the close button on any iPhone
        VStack(spacing: 0) {
            Text(title).font(.system(size: u(8.5), weight: .semibold)).foregroundStyle(PhoneTheme.soft)
                .textCase(.uppercase)
            Text(value).font(.system(size: u(13), weight: .heavy, design: .rounded)).monospacedDigit()
        }
        .lineLimit(1).fixedSize()
        .padding(.horizontal, u(10)).frame(height: u(34))
        .background(.white.opacity(0.08), in: Capsule())
        .accessibilityElement(children: .combine)
    }

    static func clock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    // MARK: Rules

    private var rules: some View {
        VStack(spacing: u(14)) {
            Spacer(minLength: 0)
            Text("🃏").font(.system(size: u(48)))
            Text(loc("Memory des grimaces")).font(.system(size: u(22), weight: .heavy, design: .rounded))
            Text(loc("Six grimaces de Yumi, cachées deux fois chacune. Retourne les cartes deux par deux et retrouve les paires."))
                .font(.system(size: u(13))).foregroundStyle(PhoneTheme.soft)
                .multilineTextAlignment(.center).padding(.horizontal, u(16))
            VStack(alignment: .leading, spacing: u(6)) {
                rule("🎯", loc("6 coups sans erreur : 100 points"))
                rule("🔁", loc("Chaque coup en plus coûte quelques points"))
                rule("⏱️", loc("Prends ton temps : le chrono est juste pour le plaisir"))
            }
            .padding(u(12))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: u(16), style: .continuous))
            Spacer(minLength: 0)
            Button(action: start) {
                Text(loc("C'est parti !")).font(.system(size: u(15), weight: .heavy, design: .rounded))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity).frame(height: u(46))
                    .background(YumiRGB(hex: 0xF4F5F8).color, in: Capsule())
            }
            .buttonStyle(PhonePressStyle())
        }
    }

    private func rule(_ emoji: String, _ text: String) -> some View {
        HStack(spacing: u(8)) {
            Text(emoji).font(.system(size: u(14)))
            Text(text).font(.system(size: u(12.5)))
        }
    }

    // MARK: Board

    private var board: some View {
        GeometryReader { geo in
            let spacing = u(8)
            let width = (geo.size.width - spacing * 2) / 3
            let height = min(width * 1.25, (geo.size.height - spacing * 3) / 4)
            let columns = Array(repeating: GridItem(.fixed(width), spacing: spacing), count: 3)
            LazyVGrid(columns: columns, spacing: spacing) {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    PhoneMemoryCardView(card: card, growth: growth, reduceMotion: reduceMotion)
                        .frame(width: width, height: height)
                        .onTapGesture { turn(index) }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(label(of: card)))
                        .accessibilityAddTraits(.isButton)
                }
            }
            .frame(maxHeight: .infinity, alignment: .center)
        }
    }

    private func label(of card: PhoneMemoryCard) -> String {
        guard card.up || card.matched else { return loc("Carte cachée") }
        return card.matched ? loc("\(card.face.name), paire trouvée") : card.face.name
    }

    // MARK: End

    private var end: some View {
        let time = ((ended ?? Date()).timeIntervalSince(started))
        return ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(spacing: u(12)) {
                PhoneMiniYumi(state: .idle, mood: score >= 70 ? .happy : .wink, growth: growth)
                    .frame(width: u(110), height: u(110))
                Text(score >= 70 ? loc("Bravo !") : loc("Bien joué !"))
                    .font(.system(size: u(24), weight: .heavy, design: .rounded))
                Text(loc("\(score) points")).font(.system(size: u(17), weight: .bold)).foregroundStyle(PhoneTheme.amber)
                    .monospacedDigit()
                HStack(spacing: u(8)) {
                    endStat("\(moves)", loc("coups"))
                    endStat(Self.clock(time), loc("de partie"))
                    endStat("\(PhoneMemoryFace.allCases.count)", loc("paires"))
                }
                Button {
                    guard !finished else { return }
                    finished = true
                    finish(score)
                } label: {
                    Text(loc("Terminer")).font(.system(size: u(15), weight: .heavy, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity).frame(height: u(46))
                        .background(YumiRGB(hex: 0xF4F5F8).color, in: Capsule())
                }
                .buttonStyle(PhonePressStyle())
                .padding(.top, u(4))
            }
            .padding(u(18))
            .background(YumiRGB(hex: 0x15171F).color, in: RoundedRectangle(cornerRadius: u(26), style: .continuous))
            .padding(.horizontal, u(22))
        }
    }

    private func endStat(_ value: String, _ title: String) -> some View {
        VStack(spacing: u(1)) {
            Text(value).font(.system(size: u(16), weight: .heavy, design: .rounded)).monospacedDigit()
            Text(title).font(.system(size: u(10), weight: .semibold)).foregroundStyle(PhoneTheme.soft)
        }
        .frame(maxWidth: .infinity).padding(.vertical, u(8))
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: u(12), style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: Play

    private func start() {
        cards = PhoneMemoryFace.allCases.flatMap { [PhoneMemoryCard(face: $0), PhoneMemoryCard(face: $0)] }.shuffled()
        turned = []
        moves = 0
        started = Date()
        ended = nil
        phase = .playing
        SoundEngine.shared.play("go")
    }

    private func turn(_ index: Int) {
        guard phase == .playing, !waiting, cards.indices.contains(index),
              !cards[index].up, !cards[index].matched, turned.count < 2 else { return }
        withAnimation(flip) { cards[index].up = true }
        SoundEngine.shared.play("flip")
        turned.append(index)
        guard turned.count == 2 else { return }
        moves += 1
        let (a, b) = (turned[0], turned[1])
        if cards[a].face == cards[b].face {
            withAnimation(.spring(duration: 0.35)) {
                cards[a].matched = true
                cards[b].matched = true
            }
            SoundEngine.shared.play("match")
            turned = []
            if cards.allSatisfy(\.matched) {
                ended = Date()
                SoundEngine.shared.play("win")
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.7))
                    phase = .over
                }
            } else {
                SoundEngine.shared.play("nomatch")
            }
        } else {
            waiting = true
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.9))
                withAnimation(flip) {
                    cards[a].up = false
                    cards[b].up = false
                }
                turned = []
                waiting = false
            }
        }
    }

    private var flip: Animation { reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.45, bounce: 0.2) }
}

/// The six faces of the game.
enum PhoneMemoryFace: CaseIterable {
    case happy, curious, surprised, wink, annoyed, asleep

    var mood: YumiMood {
        switch self {
        case .happy: .happy
        case .curious: .curious
        case .surprised: .surprised
        case .wink: .wink
        case .annoyed: .annoyed
        case .asleep: .asleep
        }
    }

    var state: BotState { self == .asleep ? .sleeping : .idle }

    var tint: Color {
        switch self {
        case .happy: PhoneTheme.amber
        case .curious: PhoneTheme.blue
        case .surprised: PhoneTheme.pink
        case .wink: PhoneTheme.mint
        case .annoyed: PhoneTheme.coral
        case .asleep: PhoneTheme.violet
        }
    }

    var name: String {
        switch self {
        case .happy: loc("Yumi content")
        case .curious: loc("Yumi curieux")
        case .surprised: loc("Yumi surpris")
        case .wink: loc("Yumi qui fait un clin d'œil")
        case .annoyed: loc("Yumi qui boude")
        case .asleep: loc("Yumi qui dort")
        }
    }
}

struct PhoneMemoryCard: Identifiable {
    let id = UUID()
    let face: PhoneMemoryFace
    var up = false
    var matched = false
}

/// A card: its back, a little star of his rim, or his face once turned. The Yumi on it only
/// moves while the card is up.
private struct PhoneMemoryCardView: View {
    let card: PhoneMemoryCard
    let growth: YumiGrowth
    let reduceMotion: Bool

    private var shown: Bool { card.up || card.matched }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: u(14), style: .continuous)
        ZStack {
            // The face
            ZStack {
                shape.fill(card.face.tint.opacity(card.matched ? 0.24 : 0.16))
                PhoneYumiPicture(state: card.face.state, mood: card.face.mood, growth: growth)
                    .padding(u(8))
            }
            .overlay(shape.strokeBorder(card.face.tint.opacity(card.matched ? 0.8 : 0.4), lineWidth: card.matched ? 2 : 1))
            .rotation3DEffect(.degrees(reduceMotion ? 0 : (shown ? 0 : -180)), axis: (x: 0, y: 1, z: 0))
            .opacity(shown ? 1 : 0)
            // The back
            ZStack {
                shape.fill(LinearGradient(colors: [PhoneTheme.deep, PhoneTheme.night], startPoint: .top, endPoint: .bottom))
                shape.strokeBorder(PhoneTheme.rim.opacity(0.5), lineWidth: 1)
                Image(systemName: "sparkle").font(.system(size: u(22), weight: .semibold))
                    .foregroundStyle(PhoneTheme.rim)
            }
            .rotation3DEffect(.degrees(reduceMotion ? 0 : (shown ? 180 : 0)), axis: (x: 0, y: 1, z: 0))
            .opacity(shown ? 0 : 1)
        }
        .scaleEffect(card.matched && !reduceMotion ? 0.96 : 1)
        .contentShape(shape)
    }
}
