import SwiftUI

/// The moment he evolves, full screen (screen 3 of `design/refonte-ile/compagnon.html`): on a dark
/// backdrop he shakes in his old look, a flash of light, and he is there in his new one, all
/// happy. A Yumi of his own: the home tab's one keeps running underneath.
struct PhoneEvolutionMoment: View {
    let change: PhoneEvolving
    let close: () -> Void

    @State private var engine = BotEngine()
    @State private var phase = Phase.before
    @State private var flash = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Phase { case before, shaking, after }

    var body: some View {
        ZStack {
            PhoneTheme.ground.ignoresSafeArea()
            RadialGradient(colors: [PhoneTheme.violet.opacity(phase == .after ? 0.45 : 0.25), .clear],
                           center: .init(x: 0.5, y: 0.4), startRadius: 10, endRadius: 360)
                .ignoresSafeArea()
                .animation(.easeOut(duration: 0.8), value: phase)
            VStack(spacing: u(14)) {
                Spacer()
                Text(phase == .after ? loc("Évolution") : loc("Il se passe quelque chose…"))
                    .phoneEyebrow(PhoneTheme.amber)
                    .contentTransition(.opacity)
                YumiStage(engine: engine, followsPointer: false)
                    .frame(width: u(190), height: u(190))
                    .scaleEffect(phase == .shaking && !reduceMotion ? 1.08 : 1)
                    .animation(.easeInOut(duration: 1.6), value: phase)
                    .accessibilityHidden(true)
                if phase == .after {
                    VStack(spacing: u(8)) {
                        Text(PhoneEvolutionText.title(change.to))
                            .font(.system(size: u(22), weight: .heavy, design: .rounded))
                            .multilineTextAlignment(.center)
                        Text(PhoneEvolutionText.line(change.to))
                            .font(.system(size: u(13))).foregroundStyle(PhoneTheme.soft)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, u(26))
                    .transition(.opacity.combined(with: .offset(y: 12)))
                }
                Spacer()
                if phase == .after {
                    Button(action: close) {
                        Text(loc("Trop bien !"))
                            .font(.system(size: u(15), weight: .bold))
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity).frame(height: u(46))
                            .background(PhoneTheme.amber, in: Capsule())
                    }
                    .buttonStyle(PhonePressStyle())
                    .padding(.horizontal, u(24))
                    .transition(.opacity)
                }
            }
            .padding(.bottom, u(24))
            Color.white.opacity(flash).ignoresSafeArea().allowsHitTesting(false)
        }
        .task { await play() }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func play() async {
        engine.setLook(accent: .current(), costume: .none)
        engine.setGrowth(PhoneCompanion.growth(change.from))
        engine.setState(.idle, force: true)
        try? await Task.sleep(for: .seconds(0.6))
        phase = .shaking
        // In his old look, he trembles more and more
        if !reduceMotion {
            for _ in 0..<4 {
                engine.play(.shake)
                try? await Task.sleep(for: .seconds(0.45))
            }
        } else {
            try? await Task.sleep(for: .seconds(0.8))
        }
        withAnimation(.easeIn(duration: reduceMotion ? 0.35 : 0.18)) { flash = reduceMotion ? 0.5 : 1 }
        try? await Task.sleep(for: .seconds(0.22))
        // Under the light, the new look
        engine.setGrowth(PhoneCompanion.growth(change.to))
        engine.setState(.idle, force: true)
        engine.play(.celebrate)
        engine.triggerEmote(.love)
        SoundEngine.shared.play("evolve")
        withAnimation(.spring(duration: 0.5)) { phase = .after }
        withAnimation(.easeOut(duration: 0.7)) { flash = 0 }
    }
}

/// What the moment says, for each stage he reaches.
enum PhoneEvolutionText {
    static func title(_ stage: Stage) -> String {
        let name = AppIdentity.characterName
        return switch stage {
        case .baby: loc("\(name) est tout neuf !")
        case .child: loc("\(name) est devenu un enfant !")
        case .teen(let branch): loc("\(name) est devenu un ado \(PhoneStageName.of(branch)) !")
        case .adult(let branch): loc("\(name) est devenu un adulte \(PhoneStageName.of(branch)) !")
        }
    }

    static func line(_ stage: Stage) -> String {
        switch stage {
        case .baby: loc("Prends bien soin de lui.")
        case .child: loc("Plus grand et plus curieux : il a hâte d'apprendre plein de choses avec toi.")
        case .teen(.gourmand): loc("Tous ces plats variés l'ont rendu gourmand. Regarde ses bonnes joues !")
        case .teen(.sportif): loc("Tous ces jeux l'ont rendu sportif. Il a même mis son bandeau !")
        case .teen(.savant): loc("Toutes ces anecdotes l'ont rendu savant. Regarde ses lunettes !")
        case .adult(.gourmand): loc("Gourmand pour de bon, et maintenant des étoiles brillent autour de lui.")
        case .adult(.sportif): loc("Sportif pour de bon, et maintenant des étoiles brillent autour de lui.")
        case .adult(.savant): loc("Savant pour de bon, et maintenant des étoiles brillent autour de lui.")
        }
    }
}
