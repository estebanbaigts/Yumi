import SwiftUI

// MARK: - Yumi

/// Yumi himself, drawn by the same engine and renderer as in the notch of the Mac. The same
/// character on every screen (`PhoneCharacter`): a tap makes him jump and say the next thing,
/// the finger is followed by his eyes.
struct PhoneYumi: View {
    let character: PhoneCharacter
    var size: CGFloat = 160
    var showsRemark = false

    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { geo in
                YumiStage(engine: character.engine, paused: !character.onScreen, followsPointer: false)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let x = (drag.location.x - geo.size.width / 2) / max(geo.size.width, 1)
                            let y = (drag.location.y - geo.size.height / 2) / max(geo.size.height, 1)
                            character.look(at: CGPoint(x: tanh(x * 3), y: tanh(y * 3)))
                        }
                        .onEnded { drag in
                            character.look(at: nil)
                            // A touch that did not travel is a tap
                            if hypot(drag.translation.width, drag.translation.height) < 8 { character.tapped() }
                        })
            }
            .frame(width: size, height: size)
            .background {
                // The home screen tells the opening where he lives
                if showsRemark {
                    GeometryReader { geo in
                        Color.clear
                            .onAppear { character.homeFrame = geo.frame(in: .global) }
                            .onChange(of: geo.frame(in: .global)) { _, frame in character.homeFrame = frame }
                    }
                }
            }
            if showsRemark, !character.remark.isEmpty {
                Text(character.remark)
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.white.opacity(0.08), in: Capsule())
                    .overlay(Capsule().strokeBorder(PhoneTheme.rim.opacity(0.5), lineWidth: 0.8))
                    .id(character.remarkID)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: character.remarkID)
        .onAppear { character.appear() }
        .onReceive(NotificationCenter.default.publisher(for: .botDizzy)) { _ in character.dizzy() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(AppIdentity.characterName))
        .accessibilityAddTraits(.isButton)
    }
}

extension View {
    /// After the opening, the home screen's content comes in under him, one piece after the other.
    func phoneReveal(_ shown: Bool, step: Int) -> some View {
        opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 14)
            .animation(.easeOut(duration: 0.45).delay(Double(step) * 0.07), value: shown)
    }
}

/// A Yumi of his own for a sheet: no greeting, no sound, only the state he shows. `growth`: how
/// grown-up he looks (the Carnet draws each stage with one); nil keeps his usual look. `paused`
/// holds him still (a stage not reached yet).
struct PhoneMiniYumi: View {
    var state: BotState
    var mood: YumiMood? = nil
    var growth: YumiGrowth? = nil
    var paused = false
    @State private var engine = BotEngine()

    var body: some View {
        YumiStage(engine: engine, paused: paused, followsPointer: false)
            .onAppear {
                // The companion wears no costume of the Mac (the wardrobe comes later)
                engine.setLook(accent: .current(), costume: .none)
                if let growth { engine.setGrowth(growth) }
                engine.setState(state, force: true)
                if let mood { engine.setMood(mood) }
            }
            .onChange(of: growth) { _, growth in
                if let growth { engine.setGrowth(growth) }
            }
            .accessibilityHidden(true)
    }
}
