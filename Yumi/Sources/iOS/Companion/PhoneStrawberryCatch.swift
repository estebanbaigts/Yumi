import SwiftUI
import UIKit

// MARK: - The round, without a view

/// What falls in Attrape-fraises. Fruits fill his tummy, the strawberry most of all; broccoli and
/// chili are the traps.
enum CatchFood: CaseIterable, Sendable {
    case strawberry, cherry, banana, grapes, peach, cupcake, broccoli, chili

    var emoji: String {
        switch self {
        case .strawberry: "🍓"
        case .cherry: "🍒"
        case .banana: "🍌"
        case .grapes: "🍇"
        case .peach: "🍑"
        case .cupcake: "🧁"
        case .broccoli: "🥦"
        case .chili: "🌶️"
        }
    }

    /// Points for one in his mouth, before the combo.
    var points: Int {
        switch self {
        case .strawberry: 2
        case .cherry, .banana, .grapes, .peach: 1
        case .cupcake: 4
        case .broccoli, .chili: -3
        }
    }

    var isGood: Bool { points > 0 }

    /// How often it falls, against the others.
    var weight: Int {
        switch self {
        case .strawberry: 36
        case .cherry: 10
        case .banana, .grapes: 9
        case .peach: 7
        case .cupcake: 5
        case .broccoli: 16
        case .chili: 10
        }
    }
}

/// One thing falling: its centre, in the points of the field.
struct CatchItem: Identifiable, Sendable {
    var id: Int
    var food: CatchFood
    var x: CGFloat
    var y: CGFloat
    /// Points per second, downwards.
    var speed: CGFloat
    /// Degrees per second.
    var spin: Double
    var angle: Double = 0
}

/// A « +2 » rising from his mouth for a moment.
struct CatchFloater: Identifiable, Sendable {
    enum Tone: Sendable { case good, gold, bad }
    var id: Int
    var text: String
    var x: CGFloat
    var y: CGFloat
    var tone: Tone
    var age: Double = 0
}

/// What a step of the round produced, for the view to react.
enum CatchEvent: Equatable, Sendable {
    case caught(CatchFood, gain: Int)
    case swallowed(CatchFood)
    case missed(CatchFood)
    /// Five catches in a row: points count double from now on.
    case comboStarted
    case ended
}

/// Whether Yumi's mouth takes an item, as pure arithmetic: the item's centre went through the
/// band around his mouth during the step (so a fast item never jumps over it), close enough
/// to him across.
enum CatchHit {
    /// Half the height of the band around his mouth.
    static let band: CGFloat = 20

    static func catches(x: CGFloat, from previousY: CGFloat, to y: CGFloat,
                        yumiX: CGFloat, mouthY: CGFloat, reach: CGFloat) -> Bool {
        previousY <= mouthY + band && y >= mouthY - band && abs(x - yumiX) <= reach
    }
}

/// A small random generator that can be seeded (SplitMix64), so that a round can be replayed
/// in a test.
struct CatchRandom: RandomNumberGenerator, Sendable {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    init() { state = UInt64.random(in: 0...UInt64.max) }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// A round of Attrape-fraises: 20 seconds, things falling faster and faster, Yumi at the bottom
/// following the finger. Everything is here, the view only draws it and plays the reactions.
struct StrawberryCatchRound: Sendable {
    static let duration: Double = 20
    /// Catches in a row before points count double.
    static let comboStart = 5
    /// The points that make a perfect round: the score out of 100 is `points × 100 / perfect`.
    static let perfect = 50
    /// The field of the workshop was about 420 points tall: speeds are scaled from there.
    static let referenceHeight: CGFloat = 420

    private(set) var size: CGSize
    private(set) var elapsed: Double = 0
    private(set) var yumiX: CGFloat
    private(set) var targetX: CGFloat
    private(set) var items: [CatchItem] = []
    private(set) var floaters: [CatchFloater] = []
    private(set) var points = 0
    private(set) var caught = 0
    private(set) var strawberries = 0
    private(set) var swallowed = 0
    private(set) var missed = 0
    private(set) var combo = 0
    private(set) var bestCombo = 0
    /// Seconds of shaking left, after a trap.
    private(set) var shake: Double = 0
    private var spawnIn: Double = 0.4
    private var nextID = 0
    private var random: CatchRandom

    init(size: CGSize, random: CatchRandom = CatchRandom()) {
        self.size = size
        self.random = random
        yumiX = size.width / 2
        targetX = size.width / 2
    }

    var timeLeft: Double { max(0, Self.duration - elapsed) }
    var progress: Double { min(1, elapsed / Self.duration) }
    var isOver: Bool { elapsed >= Self.duration }
    var doubled: Bool { combo >= Self.comboStart }

    /// The round out of 100, for `Companion.played`. Traps already took their points back.
    var score: Int { min(100, max(0, points) * 100 / Self.perfect) }

    /// Yumi's size, a fifth of the width, kept readable on every phone.
    var yumiSize: CGFloat { min(104, max(68, size.width * 0.22)) }
    var itemSize: CGFloat { min(44, max(30, size.width * 0.095)) }
    /// Where his mouth is, from the top of the field.
    var mouthY: CGFloat { size.height - yumiSize * 0.62 }
    /// How far across from him an item is still caught.
    var reach: CGFloat { yumiSize * 0.42 + itemSize * 0.2 }

    /// The field changed size (rotation, first layout): everything keeps its place in proportion.
    mutating func resize(to newSize: CGSize) {
        guard newSize != size, newSize.width > 0, newSize.height > 0 else { return }
        if size.width > 0 {
            let ratio = newSize.width / size.width
            yumiX *= ratio
            targetX *= ratio
            for index in items.indices { items[index].x *= ratio }
        } else {
            yumiX = newSize.width / 2
            targetX = newSize.width / 2
        }
        size = newSize
    }

    /// Where the finger wants him; he slides there.
    mutating func move(to x: CGFloat) {
        let margin = yumiSize * 0.4
        targetX = min(max(x, margin), max(margin, size.width - margin))
    }

    /// One frame of the round, `dt` seconds long (capped, so a hiccup never teleports things).
    mutating func step(_ dt: Double) -> [CatchEvent] {
        guard !isOver, size.width > 0, size.height > 0 else { return [] }
        let dt = min(max(dt, 0), 0.05)
        var events: [CatchEvent] = []
        elapsed += dt
        shake = max(0, shake - dt)

        // He follows the finger, quickly but not at once
        yumiX += (targetX - yumiX) * min(1, CGFloat(dt) * 11)

        // Something new falls, more and more often, until the last half second
        spawnIn -= dt
        if spawnIn <= 0, timeLeft > 0.6 {
            spawnIn = 0.62 - 0.26 * progress + Double.random(in: 0...0.12, using: &random)
            spawn()
        }

        var kept: [CatchItem] = []
        kept.reserveCapacity(items.count)
        for var item in items {
            let previousY = item.y
            item.y += item.speed * CGFloat(dt)
            item.angle += item.spin * dt
            if CatchHit.catches(x: item.x, from: previousY, to: item.y, yumiX: yumiX, mouthY: mouthY, reach: reach) {
                events.append(contentsOf: take(item.food))
            } else if item.y - itemSize > size.height {
                if item.food.isGood {
                    missed += 1
                    combo = 0
                    events.append(.missed(item.food))
                }
            } else {
                kept.append(item)
            }
        }
        items = kept

        for index in floaters.indices { floaters[index].age += dt }
        floaters.removeAll { $0.age > 0.8 }

        if isOver {
            // Nothing steps once the round is over: what still falls or floats would stay frozen
            // behind the end card
            items = []
            floaters = []
            events.append(.ended)
        }
        return events
    }

    private mutating func spawn() {
        let total = CatchFood.allCases.reduce(0) { $0 + $1.weight }
        var pick = Int.random(in: 0..<total, using: &random)
        var food = CatchFood.strawberry
        for candidate in CatchFood.allCases {
            if pick < candidate.weight { food = candidate; break }
            pick -= candidate.weight
        }
        let margin = itemSize * 0.6
        let x = CGFloat.random(in: margin...max(margin, size.width - margin), using: &random)
        let scale = size.height / Self.referenceHeight
        let speed = (150 + 130 * CGFloat(progress) + CGFloat.random(in: 0...40, using: &random)) * scale
        let spin = Double.random(in: -80...80, using: &random)
        items.append(CatchItem(id: nextID, food: food, x: x, y: -itemSize, speed: speed, spin: spin))
        nextID += 1
    }

    /// An item in his mouth.
    private mutating func take(_ food: CatchFood) -> [CatchEvent] {
        if !food.isGood {
            points = max(0, points + food.points)
            swallowed += 1
            combo = 0
            shake = 0.35
            float("\(food.points)".replacingOccurrences(of: "-", with: "−"), tone: .bad)
            return [.swallowed(food)]
        }
        combo += 1
        bestCombo = max(bestCombo, combo)
        let gain = food.points * (doubled ? 2 : 1)
        points += gain
        caught += 1
        if food == .strawberry { strawberries += 1 }
        float("+\(gain)", tone: food == .cupcake ? .gold : .good)
        var events: [CatchEvent] = [.caught(food, gain: gain)]
        if combo == Self.comboStart { events.append(.comboStarted) }
        return events
    }

    private mutating func float(_ text: String, tone: CatchFloater.Tone) {
        floaters.append(CatchFloater(id: nextID, text: text, x: yumiX, y: mouthY - yumiSize * 0.45, tone: tone))
        nextID += 1
    }
}

// MARK: - The game on screen

/// Attrape-fraises (screen 7 of `design/refonte-ile/compagnon/07-jeux.html`): Yumi at the bottom
/// follows the finger and catches what falls for 20 seconds. `finish` gets the best score of the
/// rounds played, once, when the person taps Terminer or the game closes after a round; never
/// if they quit before the end of the first one.
struct PhoneStrawberryCatch: View {
    let game: PhoneCompanion
    let finish: (Int) -> Void

    init(game: PhoneCompanion, finish: @escaping (Int) -> Void) {
        self.game = game
        self.finish = finish
    }

    private enum Phase: Equatable { case intro, countdown, playing, paused, ended }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @State private var round = StrawberryCatchRound(size: .zero)
    @State private var phase: Phase = .intro
    @State private var engine = BotEngine()
    @State private var lastTick: Date?
    @State private var count: Int?
    @State private var countdownID = 0
    @State private var bubble: String?
    /// Round time until which the bubble, and his face of the moment, stay.
    @State private var bubbleUntil: Double = 0
    @State private var faceUntil: Double = 0
    @State private var best: Int?
    @State private var reported = false
    @State private var lastScore = 0
    @State private var haptic = UIImpactFeedbackGenerator(style: .light)
    @State private var warning = UINotificationFeedbackGenerator()

    var body: some View {
        ZStack {
            PhoneTheme.background
            VStack(spacing: u(8)) {
                hud
                timeBar
                field
                Text(loc("Glisse le doigt, ou touche l'endroit où il doit aller."))
                    .font(.system(size: u(11))).foregroundStyle(PhoneTheme.dim)
                    .multilineTextAlignment(.center)
                    .opacity(phase == .playing || phase == .countdown ? 1 : 0)
            }
            .padding(.horizontal, u(12))
            .padding(.bottom, u(8))
            switch phase {
            case .intro: overlay { intro }
            case .paused: overlay { paused }
            case .ended: overlay { ended }
            case .countdown, .playing: EmptyView()
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(phase == .playing)
        .onAppear(perform: setUp)
        .onDisappear(perform: closed)
        .onChange(of: scenePhase) { _, scene in
            if scene != .active, phase == .playing { pause() }
        }
        .task(id: countdownID) { await runCountdown() }
    }

    // MARK: Top

    private var hud: some View {
        HStack(spacing: u(8)) {
            Button {
                if phase == .playing { pause() } else { quit() }
            } label: {
                Image(systemName: phase == .playing ? "pause.fill" : "xmark")
                    .font(.system(size: u(13), weight: .bold))
                    .frame(width: u(34), height: u(34))
                    .background(.white.opacity(0.1), in: Circle())
            }
            .buttonStyle(PhonePressStyle())
            .accessibilityLabel(phase == .playing ? loc("Mettre en pause") : loc("Quitter la partie"))

            HStack(spacing: u(6)) {
                stat(loc("Score"), "\(round.points)")
                stat("🍓", "\(round.strawberries)")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(loc("\(round.points) points, \(round.strawberries) fraises"))

            Spacer(minLength: 0)

            let left = Int(round.timeLeft.rounded(.up))
            Text(loc("\(left) s"))
                .font(.system(size: u(15), weight: .heavy, design: .rounded)).monospacedDigit()
                .foregroundStyle(round.timeLeft <= 5 && phase != .intro ? PhoneTheme.refuse : .white)
                .padding(.horizontal, u(10)).frame(height: u(30))
                .background(.white.opacity(0.08), in: Capsule())
                .accessibilityLabel(loc("\(left) secondes restantes"))
        }
        .padding(.top, u(4))
    }

    private func stat(_ title: String, _ value: String) -> some View {
        HStack(spacing: u(4)) {
            Text(title).font(.system(size: u(11), weight: .semibold)).foregroundStyle(PhoneTheme.soft)
            Text(verbatim: value).font(.system(size: u(15), weight: .heavy, design: .rounded)).monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(.horizontal, u(10)).frame(height: u(30))
        .background(.white.opacity(0.08), in: Capsule())
    }

    private var timeBar: some View {
        GeometryReader { geo in
            let left = round.timeLeft / StrawberryCatchRound.duration
            let color = round.timeLeft <= 5 ? PhoneTheme.refuse : round.timeLeft <= 10 ? PhoneTheme.amber : PhoneTheme.allow
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.08))
                Capsule().fill(color).frame(width: geo.size.width * left)
            }
        }
        .frame(height: u(5))
        .accessibilityHidden(true)
    }

    // MARK: Field

    private var field: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                TimelineView(.animation(paused: phase != .playing)) { timeline in
                    Canvas { context, _ in draw(in: &context) }
                        .onChange(of: timeline.date) { _, date in tick(date) }
                }
                ground
                yumi
                // Hidden under a card (rules, pause, end), where it would only peek out
                if let bubble, phase == .countdown || phase == .playing {
                    Text(bubble)
                        .font(.system(size: u(13), weight: .semibold)).lineLimit(1)
                        .padding(.horizontal, u(10)).padding(.vertical, u(5))
                        .background(.white.opacity(0.14), in: Capsule())
                        .fixedSize()
                        .position(x: min(max(round.yumiX, u(60)), max(u(60), round.size.width - u(60))),
                                  y: round.size.height - round.yumiSize - u(18))
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
                if let count {
                    Text(count > 0 ? "\(count)" : loc("Go !"))
                        .font(.system(size: u(64), weight: .black, design: .rounded))
                        .foregroundStyle(PhoneTheme.rim)
                        .id(count)
                        .transition(reduceMotion ? .opacity : .scale(scale: 1.6).combined(with: .opacity))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipShape(RoundedRectangle(cornerRadius: u(20), style: .continuous))
            .background(PhoneTheme.ink.opacity(0.6), in: RoundedRectangle(cornerRadius: u(20), style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: u(20), style: .continuous)
                    .strokeBorder(round.shake > 0 ? PhoneTheme.refuse.opacity(0.6) : .white.opacity(0.06), lineWidth: 1)
            }
            .offset(x: reduceMotion ? 0 : shakeOffset)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                guard phase == .playing || phase == .countdown else { return }
                round.move(to: drag.location.x)
            })
            .onAppear { round.resize(to: geo.size) }
            .onChange(of: geo.size) { _, size in round.resize(to: size) }
            .animation(.easeOut(duration: 0.2), value: bubble)
            .animation(reduceMotion ? nil : .spring(duration: 0.35), value: count)
        }
    }

    private var shakeOffset: CGFloat {
        guard round.shake > 0 else { return 0 }
        return CGFloat(sin(round.shake * 70) * 6 * (round.shake / 0.35))
    }

    private var ground: some View {
        LinearGradient(colors: [.clear, PhoneTheme.violet.opacity(0.18)], startPoint: .top, endPoint: .bottom)
            .frame(height: u(36))
            .frame(maxHeight: .infinity, alignment: .bottom)
            .allowsHitTesting(false)
    }

    private var yumi: some View {
        let lean = reduceMotion ? 0 : min(10, max(-10, Double(round.targetX - round.yumiX) * 0.12))
        return YumiStage(engine: engine, paused: false, followsPointer: false)
            .frame(width: round.yumiSize, height: round.yumiSize)
            .rotationEffect(.degrees(lean), anchor: .bottom)
            .position(x: round.yumiX, y: round.size.height - round.yumiSize / 2 - u(4))
            .accessibilityElement()
            .accessibilityLabel(loc("Yumi"))
            .accessibilityHint(loc("Balaie vers le haut ou le bas pour le déplacer."))
            .accessibilityAdjustableAction { direction in
                let stepX = round.size.width / 6
                switch direction {
                case .increment: round.move(to: round.targetX + stepX)
                case .decrement: round.move(to: round.targetX - stepX)
                @unknown default: break
                }
            }
    }

    /// The falling things and the floating points, drawn in one pass.
    private func draw(in context: inout GraphicsContext) {
        var glyphs: [CatchFood: GraphicsContext.ResolvedText] = [:]
        for item in round.items {
            let glyph = glyphs[item.food] ?? context.resolve(Text(verbatim: item.food.emoji).font(.system(size: round.itemSize)))
            glyphs[item.food] = glyph
            var layer = context
            layer.translateBy(x: item.x, y: item.y)
            if item.food == .cupcake {
                let r = round.itemSize * 0.75
                layer.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)),
                           with: .radialGradient(Gradient(colors: [PhoneTheme.amber.opacity(0.55), .clear]),
                                                 center: .zero, startRadius: 0, endRadius: r))
            }
            if !reduceMotion { layer.rotate(by: .degrees(item.angle)) }
            layer.draw(glyph, at: .zero)
        }
        for floater in round.floaters {
            let fade = 1 - floater.age / 0.8
            let color: Color = switch floater.tone {
            case .good: PhoneTheme.allow
            case .gold: PhoneTheme.amber
            case .bad: PhoneTheme.refuse
            }
            var layer = context
            layer.opacity = fade
            let rise = reduceMotion ? 0 : CGFloat(floater.age) * 40
            layer.draw(Text(verbatim: floater.text).font(.system(size: u(17), weight: .heavy, design: .rounded)).foregroundStyle(color),
                       at: CGPoint(x: floater.x, y: floater.y - rise))
        }
        if round.doubled, phase == .playing {
            context.draw(Text(loc("🔥 \(round.combo) d'affilée · ×2"))
                            .font(.system(size: u(12), weight: .bold)).foregroundStyle(PhoneTheme.amber),
                         at: CGPoint(x: round.size.width / 2, y: u(16)))
        }
    }

    // MARK: Cards over the field

    private func overlay<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: u(12)) { content() }
                .padding(u(18))
                .frame(maxWidth: u(290))
                .background(PhoneTheme.ink, in: RoundedRectangle(cornerRadius: u(24), style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: u(24), style: .continuous).strokeBorder(PhoneTheme.rim.opacity(0.35), lineWidth: 1))
                .padding(.horizontal, u(16))
        }
        .transition(.opacity)
    }

    private var intro: some View {
        Group {
            Text(verbatim: "🍓").font(.system(size: u(40)))
            Text(loc("Attrape-fraises")).font(.system(size: u(22), weight: .bold))
            Text(loc("20 secondes pour remplir son ventre. Il ne sait pas viser, alors c'est toi qui le guides."))
                .font(.system(size: u(13))).foregroundStyle(PhoneTheme.soft).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: u(6)) {
                rule("🍓", loc("Fraise"), "+2", note: loc("son fruit préféré"), good: true)
                rule("🍒🍌🍇", loc("Autres fruits"), "+1", note: nil, good: true)
                rule("🧁", loc("Cupcake doré"), "+4", note: loc("rare"), good: true)
                rule("🥦🌶️", loc("Brocoli et piment"), "−3", note: loc("il déteste"), good: false)
                rule("🔥", loc("5 prises d'affilée"), "×2", note: nil, good: true)
            }
            bigButton(loc("C'est parti !")) { startCountdown() }
        }
    }

    private func rule(_ emoji: String, _ title: String, _ value: String, note: String?, good: Bool) -> some View {
        HStack(spacing: u(8)) {
            // A column of one width, so that every name starts at the same place
            Text(verbatim: emoji).font(.system(size: u(15))).lineLimit(1).minimumScaleFactor(0.6)
                .frame(width: u(46), alignment: .leading)
            Text(title).font(.system(size: u(13), weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
                .layoutPriority(1)
            if let note { Text(note).font(.system(size: u(11))).foregroundStyle(PhoneTheme.dim).lineLimit(1).minimumScaleFactor(0.8) }
            Spacer(minLength: 0)
            Text(verbatim: value).font(.system(size: u(14), weight: .heavy, design: .rounded))
                .foregroundStyle(good ? PhoneTheme.allow : PhoneTheme.refuse)
        }
        .accessibilityElement(children: .combine)
    }

    private var paused: some View {
        Group {
            Text(loc("Pause")).font(.system(size: u(22), weight: .bold))
            Text(loc("Les fraises attendent en l'air. Elles sont polies."))
                .font(.system(size: u(13))).foregroundStyle(PhoneTheme.soft).multilineTextAlignment(.center)
            bigButton(loc("Reprendre")) { resume() }
            ghostButton(loc("Quitter la partie")) { quit() }
        }
    }

    private var ended: some View {
        let result = Self.result(score: lastScore, swallowed: round.swallowed)
        return Group {
            Text(result.title).font(.system(size: u(22), weight: .bold))
            Text(result.line).font(.system(size: u(13))).foregroundStyle(PhoneTheme.soft)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: u(8)) {
                endStat("\(round.points)", loc("points"))
                endStat("\(round.strawberries)", loc("fraises"))
                endStat("\(round.swallowed)", loc("intrus avalés"))
            }
            VStack(spacing: u(2)) {
                Text(verbatim: "\(lastScore) / 100")
                    .font(.system(size: u(28), weight: .black, design: .rounded)).monospacedDigit()
                    .foregroundStyle(.white)
                Text(loc("note de la partie")).font(.system(size: u(11))).foregroundStyle(PhoneTheme.dim)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: u(8)) {
                ghostButton(loc("Terminer")) { done() }
                bigButton(loc("Rejouer")) { startCountdown() }
            }
        }
    }

    private func endStat(_ value: String, _ title: String) -> some View {
        VStack(spacing: u(2)) {
            Text(verbatim: value).font(.system(size: u(20), weight: .heavy, design: .rounded)).monospacedDigit()
            Text(title).font(.system(size: u(10))).foregroundStyle(PhoneTheme.dim).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, u(8))
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: u(12), style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func bigButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: u(15), weight: .bold))
                .frame(maxWidth: .infinity).frame(height: u(44))
                .background(PhoneTheme.violet, in: Capsule())
        }
        .buttonStyle(PhonePressStyle())
    }

    private func ghostButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: u(15), weight: .semibold))
                .frame(maxWidth: .infinity).frame(height: u(44))
                .background(.white.opacity(0.08), in: Capsule())
        }
        .buttonStyle(PhonePressStyle())
    }

    /// The end card, by score band.
    private static func result(score: Int, swallowed: Int) -> (title: String, line: String) {
        if score >= 80 { return (loc("Incroyable !"), loc("Il a le ventre plein, et il est fier de toi.")) }
        if score >= 50 { return (loc("Bien joué !"), loc("Il se régale. On en refait une ?")) }
        if swallowed >= 3 { return (loc("Trop de brocoli…"), loc("Il a le ventre tout vert. On en refait une, plus prudente ?")) }
        return (loc("Pas mal !"), loc("Il a encore un petit creux. Une autre ?"))
    }

    // MARK: The round

    private func setUp() {
        engine.setLook(accent: .current(), costume: .none)
        engine.setGrowth(PhoneCompanion.growth(game.state.evolution.stage))
        engine.setOutfit(game.outfit)
        engine.setState(.idle, force: true)
        engine.setMood(.happy)
        haptic.prepare()
        say(loc("Mode fraises activé. Je suis prêt !"), for: 2.5)
    }

    private func startCountdown() {
        var fresh = StrawberryCatchRound(size: round.size)
        fresh.move(to: round.targetX)
        round = fresh
        bubble = nil
        bubbleUntil = 0
        faceUntil = 0
        engine.setMood(.focused)
        engine.setRim(nil)
        withAnimation(.easeOut(duration: 0.2)) { phase = .countdown }
        countdownID += 1
    }

    private func runCountdown() async {
        guard phase == .countdown else { return }
        for n in [3, 2, 1] {
            count = n
            SoundEngine.shared.play("count")
            try? await Task.sleep(for: .seconds(0.65))
            if Task.isCancelled || phase != .countdown { count = nil; return }
        }
        count = 0
        SoundEngine.shared.play("go")
        lastTick = nil
        phase = .playing
        try? await Task.sleep(for: .seconds(0.6))
        if count == 0 { count = nil }
    }

    private func tick(_ date: Date) {
        guard phase == .playing else { return }
        let dt = lastTick.map { date.timeIntervalSince($0) } ?? 0
        lastTick = date
        for event in round.step(dt) { react(to: event) }
        if bubble != nil, round.elapsed > bubbleUntil { bubble = nil }
        if faceUntil > 0, round.elapsed > faceUntil {
            faceUntil = 0
            engine.setMood(.focused)
            engine.setRim(nil)
        }
    }

    private func react(to event: CatchEvent) {
        switch event {
        case .caught(let food, _):
            haptic.impactOccurred()
            SoundEngine.shared.play("catch")
            if food == .cupcake {
                engine.play(.jump)
                engine.triggerEmote(.surprised, duration: 1)
                face(.surprised, .joy, for: 0.8)
                say(loc("Un cupcake doré !"), for: 1)
            } else if food == .strawberry, Int.random(in: 0..<10) < 3 {
                engine.play(.pop)
                face(.happy, .joy, for: 0.6)
                say([loc("Miam !"), loc("Fraise !"), loc("Encore !"), loc("Délicieux !")].randomElement() ?? "", for: 0.9)
            } else {
                engine.play(.pop)
                face(.happy, nil, for: 0.4)
            }
        case .swallowed(let food):
            warning.notificationOccurred(.warning)
            SoundEngine.shared.play("bonk")
            engine.play(.shake)
            engine.triggerEmote(.annoyed, duration: 1)
            face(.annoyed, .error, for: 0.9)
            let lines = food == .chili
                ? [loc("Ça pique !"), loc("De l'eau, vite !"), loc("Trahison !")]
                : [loc("Beurk !"), loc("Pas le brocoli !"), loc("Trahison !")]
            say(lines.randomElement() ?? "", for: 0.9)
        case .comboStarted:
            engine.triggerEmote(.proud, duration: 1.2)
            say(loc("Combo ×2 !"), for: 1)
        case .missed:
            break
        case .ended:
            end()
        }
    }

    private func face(_ mood: YumiMood, _ rim: YumiRimTone?, for seconds: Double) {
        engine.setMood(mood)
        engine.setRim(rim)
        faceUntil = round.elapsed + seconds
    }

    private func say(_ line: String, for seconds: Double) {
        bubble = line
        bubbleUntil = round.elapsed + seconds
    }

    private func end() {
        let score = round.score
        lastScore = score
        best = max(best ?? 0, score)
        bubble = nil
        faceUntil = 0
        SoundEngine.shared.play(score >= 50 ? "win" : "end-ok")
        engine.setRim(score >= 50 ? .done : nil)
        if score >= 80 {
            engine.setMood(.happy)
            engine.play(.celebrate)
            engine.triggerEmote(.proud)
        } else if score >= 50 {
            engine.setMood(.happy)
            engine.play(.jump)
            engine.triggerEmote(.happy)
        } else if round.swallowed >= 3 {
            engine.setMood(.annoyed)
            engine.play(.shake)
        } else {
            engine.setMood(.curious)
            engine.play(.boing)
        }
        withAnimation(.easeOut(duration: 0.25)) { phase = .ended }
    }

    private func pause() {
        lastTick = nil
        withAnimation(.easeOut(duration: 0.2)) { phase = .paused }
    }

    private func resume() {
        lastTick = nil
        withAnimation(.easeOut(duration: 0.2)) { phase = .playing }
    }

    /// Out without a score, unless a round already ended (then `closed` reports it).
    private func quit() {
        dismiss()
    }

    private func done() {
        report()
        dismiss()
    }

    private func closed() {
        report()
    }

    /// `finish` once, with the best round, if one ended.
    private func report() {
        guard !reported, let best else { return }
        reported = true
        finish(best)
    }
}
