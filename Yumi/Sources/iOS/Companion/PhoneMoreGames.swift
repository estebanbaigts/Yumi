import SwiftUI

// Four more games for the Jeux tab: Pop-bulles, Quiz éclair, Suis-moi and Devine l'humeur.
// Each one ends by calling `finish` once with a score from 0 to 100, like the first two.

// MARK: - The shared frame

/// The frame every small game sits in: the rules and « Jouer », the round, then the end card
/// with the score, « Rejouer » and « Terminer ».
struct PhoneRoundFrame<Round: View>: View {
    let title: String
    let emoji: String
    let rules: [String]
    /// The score of the round just played, nil while it is not over.
    let ended: Int?
    let endLine: String
    let start: () -> Void
    let finish: () -> Void
    @ViewBuilder var round: Round

    @Environment(\.dismiss) private var dismiss
    @State private var started = false

    var body: some View {
        ZStack {
            PhoneTheme.background
            VStack(spacing: u(14)) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: u(14), weight: .bold))
                            .frame(width: u(36), height: u(36))
                            .background(.white.opacity(0.1), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(loc("Fermer")))
                    Spacer()
                    Text("\(emoji) \(title)").font(.system(size: u(16), weight: .bold))
                    Spacer()
                    Color.clear.frame(width: u(36), height: u(36))
                }
                .padding(.horizontal, u(14))
                if started {
                    round.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    intro
                }
            }
            .padding(.top, u(8))
            if let ended { endCard(ended) }
        }
    }

    private var intro: some View {
        VStack(spacing: u(14)) {
            Spacer()
            Text(emoji).font(.system(size: u(56)))
            Text(title).font(.system(size: u(24), weight: .bold))
            VStack(alignment: .leading, spacing: u(8)) {
                ForEach(rules, id: \.self) { rule in
                    Label(rule, systemImage: "sparkle").font(.system(size: u(14))).foregroundStyle(PhoneTheme.soft)
                }
            }
            .padding(u(16))
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: u(18), style: .continuous))
            Spacer()
            Button {
                started = true
                SoundEngine.shared.play("go")
                start()
            } label: {
                Text(loc("Jouer")).font(.system(size: u(17), weight: .bold)).foregroundStyle(.black)
                    .frame(maxWidth: .infinity).frame(height: u(50))
                    .background(PhoneTheme.amber, in: Capsule())
            }
            .buttonStyle(PhonePressStyle())
        }
        .padding(.horizontal, u(24)).padding(.bottom, u(24))
    }

    private func endCard(_ score: Int) -> some View {
        VStack(spacing: u(12)) {
            Text(score >= 70 ? loc("Bravo !") : score >= 40 ? loc("Pas mal !") : loc("On recommence ?"))
                .font(.system(size: u(24), weight: .bold))
            Text(endLine).font(.system(size: u(14))).foregroundStyle(PhoneTheme.soft).multilineTextAlignment(.center)
            Text(verbatim: "\(score) / 100").font(.system(size: u(30), weight: .black, design: .rounded)).monospacedDigit()
            HStack(spacing: u(10)) {
                Button { finish() } label: {
                    Text(loc("Terminer")).font(.system(size: u(15), weight: .semibold))
                        .frame(maxWidth: .infinity).frame(height: u(46))
                        .background(.white.opacity(0.1), in: Capsule())
                }
                .buttonStyle(PhonePressStyle())
                Button {
                    SoundEngine.shared.play("go")
                    start()
                } label: {
                    Text(loc("Rejouer")).font(.system(size: u(15), weight: .bold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: u(46))
                        .background(PhoneTheme.violet, in: Capsule())
                }
                .buttonStyle(PhonePressStyle())
            }
        }
        .padding(u(20))
        .background(PhoneTheme.ink, in: RoundedRectangle(cornerRadius: u(24), style: .continuous))
        .padding(.horizontal, u(20))
        .transition(.scale(scale: 0.9).combined(with: .opacity))
        .onAppear { SoundEngine.shared.play(score >= 50 ? "win" : "end-ok") }
    }
}

// MARK: - Pop-bulles

/// Fruit bubbles rise; pop them before they fly away. A broccoli bubble costs a point.
struct PhonePopBubbles: View {
    let game: PhoneCompanion
    let finish: (Int) -> Void

    private struct Bubble: Identifiable {
        let id = UUID()
        var x: CGFloat
        var born: Date
        var speed: CGFloat
        var size: CGFloat
        var good: Bool
        var emoji: String
    }

    static let length: TimeInterval = 25
    @State private var bubbles: [Bubble] = []
    @State private var popped = 0
    @State private var missed = 0
    @State private var startedAt: Date?
    @State private var ended: Int?
    @State private var lastSpawn = Date.distantPast

    private static let fruits = ["🍓", "🍌", "🍎", "🫐", "🍊", "🍇", "🍉", "🍒"]

    var body: some View {
        PhoneRoundFrame(title: loc("Pop-bulles"), emoji: "🫧",
                        rules: [loc("Touche les bulles de fruits pour les éclater."), loc("Évite les bulles de brocoli !"),
                                loc("Tu as vingt-cinq secondes.")],
                        ended: ended, endLine: loc("Bulles éclatées : \(popped)."), start: start,
                        finish: { finish(ended ?? 0) }) {
            GeometryReader { geo in
                TimelineView(.animation(paused: startedAt == nil || ended != nil)) { timeline in
                    let now = timeline.date
                    ZStack(alignment: .topLeading) {
                        ForEach(bubbles) { bubble in
                            let age = now.timeIntervalSince(bubble.born)
                            let y = geo.size.height + bubble.size - CGFloat(age) * bubble.speed
                            Text(bubble.emoji).font(.system(size: bubble.size * 0.5))
                                .frame(width: bubble.size, height: bubble.size)
                                .background(Circle().fill(.white.opacity(0.08)))
                                .overlay(Circle().strokeBorder((bubble.good ? PhoneTheme.blue : PhoneTheme.coral).opacity(0.6), lineWidth: 1.5))
                                .position(x: bubble.x * geo.size.width, y: y)
                                .onTapGesture { pop(bubble) }
                        }
                        hud(now: now)
                    }
                    .onChange(of: now) { _, now in tick(now, height: geo.size.height) }
                }
            }
            .padding(.horizontal, u(10))
        }
    }

    private func hud(now: Date) -> some View {
        let left = max(0, Self.length - now.timeIntervalSince(startedAt ?? now))
        return HStack {
            PhonePill(text: "🫧 \(popped)", label: loc("Bulles : \(popped)"))
            Spacer()
            PhonePill(text: "\(Int(left.rounded(.up))) s", label: loc("Secondes restantes : \(Int(left))"))
        }
        .padding(.horizontal, u(6))
    }

    private func start() {
        bubbles = []
        popped = 0
        missed = 0
        ended = nil
        startedAt = Date()
    }

    private func tick(_ now: Date, height: CGFloat) {
        guard let startedAt, ended == nil else { return }
        let elapsed = now.timeIntervalSince(startedAt)
        if elapsed >= Self.length {
            ended = min(100, max(0, (popped - missed) * 100 / 28))
            return
        }
        // Faster and more often as the round goes on
        let every = max(0.35, 0.9 - elapsed * 0.02)
        if now.timeIntervalSince(lastSpawn) > every {
            lastSpawn = now
            let good = Double.random(in: 0...1) > 0.2
            bubbles.append(Bubble(x: .random(in: 0.12...0.88), born: now, speed: .random(in: 110...170) + CGFloat(elapsed) * 4,
                                  size: .random(in: u(54)...u(74)), good: good,
                                  emoji: good ? (Self.fruits.randomElement() ?? "🍓") : "🥦"))
        }
        bubbles.removeAll { now.timeIntervalSince($0.born) * Double($0.speed) > Double(height + $0.size * 2) }
    }

    private func pop(_ bubble: Bubble) {
        guard ended == nil else { return }
        bubbles.removeAll { $0.id == bubble.id }
        if bubble.good {
            popped += 1
            SoundEngine.shared.play("pop")
        } else {
            missed += 1
            SoundEngine.shared.play("bonk")
        }
    }
}

// MARK: - Quiz éclair

/// Five quick questions on the anecdotes: the ones read first, then the others.
struct PhoneQuickQuiz: View {
    let game: PhoneCompanion
    let finish: (Int) -> Void

    @State private var questions: [Anecdote] = []
    @State private var index = 0
    @State private var right = 0
    @State private var picked: Int?
    @State private var ended: Int?

    var body: some View {
        PhoneRoundFrame(title: loc("Quiz éclair"), emoji: "⚡",
                        rules: [loc("Cinq questions sur les anecdotes de Yumi."), loc("Choisis la bonne réponse parmi trois."),
                                loc("Celles que tu as lues reviennent en premier !")],
                        ended: ended, endLine: loc("Bonnes réponses : \(right) sur \(questions.count)."), start: start,
                        finish: { finish(ended ?? 0) }) {
            if questions.indices.contains(index) { question(questions[index]) }
        }
    }

    private func question(_ anecdote: Anecdote) -> some View {
        VStack(spacing: u(14)) {
            Text(loc("Question \(index + 1) sur \(questions.count)")).phoneEyebrow(PhoneTheme.amber)
            Text(anecdote.emoji).font(.system(size: u(44)))
            Text(game.text(anecdote.quiz.question)).font(.system(size: u(19), weight: .bold)).multilineTextAlignment(.center)
                .padding(.horizontal, u(20))
            VStack(spacing: u(8)) {
                ForEach(Array(anecdote.quiz.answers.enumerated()), id: \.offset) { offset, choice in
                    Button { answer(offset, of: anecdote) } label: {
                        Text(game.text(choice)).font(.system(size: u(15), weight: .semibold))
                            .frame(maxWidth: .infinity).padding(.vertical, u(13))
                            .background(color(offset, anecdote), in: RoundedRectangle(cornerRadius: u(14), style: .continuous))
                    }
                    .buttonStyle(PhonePressStyle())
                    .disabled(picked != nil)
                }
            }
            .padding(.horizontal, u(20))
            if picked != nil {
                Text(game.text(anecdote.title)).font(.system(size: u(13))).foregroundStyle(PhoneTheme.soft)
                    .multilineTextAlignment(.center).padding(.horizontal, u(24))
            }
            Spacer()
        }
        .padding(.top, u(10))
    }

    private func color(_ offset: Int, _ anecdote: Anecdote) -> Color {
        guard let picked else { return .white.opacity(0.08) }
        if offset == anecdote.quiz.correct { return PhoneTheme.mint.opacity(0.45) }
        if offset == picked { return PhoneTheme.coral.opacity(0.45) }
        return .white.opacity(0.05)
    }

    private func start() {
        let read = Set(game.state.readAnecdotes)
        let pool = game.catalog.anecdotes.filter { read.contains($0.id) }.shuffled()
            + game.catalog.anecdotes.filter { !read.contains($0.id) }.prefix(20).shuffled()
        questions = Array(pool.prefix(5))
        index = 0
        right = 0
        picked = nil
        ended = nil
    }

    private func answer(_ offset: Int, of anecdote: Anecdote) {
        picked = offset
        if offset == anecdote.quiz.correct {
            right += 1
            SoundEngine.shared.play("match")
        } else {
            SoundEngine.shared.play("nomatch")
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.6))
            picked = nil
            if index + 1 < questions.count {
                index += 1
            } else {
                ended = right * 100 / max(1, questions.count)
            }
        }
    }
}

// MARK: - Suis-moi

/// Yumi plays a tune on four pads; play it back. One note more each time.
struct PhoneFollowMe: View {
    let game: PhoneCompanion
    let finish: (Int) -> Void

    @State private var tune: [Int] = []
    @State private var typed = 0
    @State private var lit: Int?
    @State private var listening = false
    @State private var ended: Int?

    private static let colors = [PhoneTheme.blue, PhoneTheme.violet, PhoneTheme.pink, PhoneTheme.amber]

    var body: some View {
        PhoneRoundFrame(title: loc("Suis-moi"), emoji: "🎵",
                        rules: [loc("Yumi joue une petite mélodie."), loc("Rejoue-la sur les quatre touches, dans le même ordre."),
                                loc("À chaque fois, une note de plus !")],
                        ended: ended, endLine: loc("Notes retenues : \(max(0, tune.count - 1))."), start: start,
                        finish: { finish(ended ?? 0) }) {
            VStack(spacing: u(16)) {
                Text(listening ? loc("À toi !") : loc("Écoute bien…"))
                    .font(.system(size: u(18), weight: .bold))
                    .foregroundStyle(listening ? PhoneTheme.mint : PhoneTheme.soft)
                Text(loc("Notes : \(tune.count)")).phoneEyebrow(PhoneTheme.soft)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: u(14)), GridItem(.flexible(), spacing: u(14))], spacing: u(14)) {
                    ForEach(0..<4, id: \.self) { pad in
                        Button { press(pad) } label: {
                            RoundedRectangle(cornerRadius: u(26), style: .continuous)
                                .fill(Self.colors[pad].opacity(lit == pad ? 1 : 0.35))
                                .frame(height: u(130))
                                .overlay(Text(["🍓", "🫐", "🌸", "⭐"][pad]).font(.system(size: u(36))))
                                .scaleEffect(lit == pad ? 1.05 : 1)
                                .animation(.spring(duration: 0.2), value: lit)
                        }
                        .buttonStyle(.plain)
                        .disabled(!listening)
                    }
                }
                .padding(.horizontal, u(20))
                Spacer()
            }
            .padding(.top, u(16))
        }
    }

    private func start() {
        tune = []
        ended = nil
        next()
    }

    /// One more note, then he plays the whole tune.
    private func next() {
        tune.append(Int.random(in: 0..<4))
        typed = 0
        listening = false
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.7))
            for pad in tune {
                light(pad)
                try? await Task.sleep(for: .seconds(max(0.32, 0.6 - Double(tune.count) * 0.02)))
            }
            listening = true
        }
    }

    private func light(_ pad: Int) {
        lit = pad
        SoundEngine.shared.play("pad\(pad + 1)")
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.25))
            if lit == pad { lit = nil }
        }
    }

    private func press(_ pad: Int) {
        guard listening, ended == nil else { return }
        light(pad)
        guard pad == tune[typed] else {
            listening = false
            SoundEngine.shared.play("bonk")
            ended = min(100, (tune.count - 1) * 12)
            return
        }
        typed += 1
        if typed == tune.count {
            listening = false
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.5))
                SoundEngine.shared.play("match")
                next()
            }
        }
    }
}

// MARK: - Devine l'humeur

/// Yumi makes a face; find the word that goes with it. Eight faces.
struct PhoneMoodGuess: View {
    let game: PhoneCompanion
    let finish: (Int) -> Void

    private struct Face: Equatable {
        var mood: YumiMood?
        var state: BotState
        var word: String
    }

    private static var faces: [Face] {
        [Face(mood: .happy, state: .idle, word: loc("Content")),
         Face(mood: .surprised, state: .idle, word: loc("Surpris")),
         Face(mood: .annoyed, state: .idle, word: loc("Grognon")),
         Face(mood: .worried, state: .idle, word: loc("Inquiet")),
         Face(mood: .wink, state: .idle, word: loc("Coquin")),
         Face(mood: .curious, state: .idle, word: loc("Curieux")),
         Face(mood: nil, state: .sleeping, word: loc("Endormi")),
         Face(mood: .thinking, state: .idle, word: loc("Pensif"))]
    }

    static let rounds = 8
    @State private var round = 0
    @State private var right = 0
    @State private var face: Face?
    @State private var choices: [String] = []
    @State private var picked: String?
    @State private var ended: Int?

    var body: some View {
        PhoneRoundFrame(title: loc("Devine l'humeur"), emoji: "🎭",
                        rules: [loc("Yumi fait une tête."), loc("Trouve le mot qui va avec, parmi trois."),
                                loc("Huit têtes à deviner.")],
                        ended: ended, endLine: loc("Humeurs devinées : \(right) sur \(Self.rounds)."), start: start,
                        finish: { finish(ended ?? 0) }) {
            VStack(spacing: u(16)) {
                Text(loc("Tête \(round + 1) sur \(Self.rounds)")).phoneEyebrow(PhoneTheme.amber)
                if let face {
                    PhoneYumiPicture(state: face.state, mood: face.mood, growth: PhoneCompanion.growth(game.state.evolution.stage),
                                     outfit: game.outfit)
                        .frame(width: u(190), height: u(190))
                        .id(round)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
                VStack(spacing: u(8)) {
                    ForEach(choices, id: \.self) { word in
                        Button { pick(word) } label: {
                            Text(word).font(.system(size: u(16), weight: .semibold))
                                .frame(maxWidth: .infinity).padding(.vertical, u(13))
                                .background(color(word), in: RoundedRectangle(cornerRadius: u(14), style: .continuous))
                        }
                        .buttonStyle(PhonePressStyle())
                        .disabled(picked != nil)
                    }
                }
                .padding(.horizontal, u(24))
                Spacer()
            }
            .padding(.top, u(10))
            .animation(.spring(duration: 0.35), value: round)
        }
    }

    private func color(_ word: String) -> Color {
        guard let picked else { return .white.opacity(0.08) }
        if word == face?.word { return PhoneTheme.mint.opacity(0.45) }
        if word == picked { return PhoneTheme.coral.opacity(0.45) }
        return .white.opacity(0.05)
    }

    private func start() {
        round = 0
        right = 0
        ended = nil
        deal()
    }

    private func deal() {
        let all = Self.faces
        let next = all.filter { $0 != face }.randomElement() ?? all[0]
        face = next
        let others = all.filter { $0.word != next.word }.shuffled().prefix(2).map(\.word)
        choices = ([next.word] + others).shuffled()
        picked = nil
    }

    private func pick(_ word: String) {
        picked = word
        if word == face?.word {
            right += 1
            SoundEngine.shared.play("match")
        } else {
            SoundEngine.shared.play("nomatch")
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.1))
            if round + 1 < Self.rounds {
                round += 1
                deal()
            } else {
                ended = right * 100 / Self.rounds
            }
        }
    }
}
