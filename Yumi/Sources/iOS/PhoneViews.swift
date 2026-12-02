import SwiftUI

// MARK: - Yumi

/// Yumi himself, drawn by the same engine and renderer as in the notch of the Mac. The same
/// character on every screen (`PhoneCharacter`): a tap makes him jump and say the next thing,
/// the finger is followed by his eyes.
struct PhoneYumi: View {
    let character: PhoneCharacter
    var size: CGFloat = 160
    var showsRemark = false
    @Environment(\.phoneTabShown) private var tabShown

    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { geo in
                // While the opening draws him, this one waits unseen: never two Yumi at once
                YumiStage(engine: character.engine, paused: !character.onScreen || !tabShown, followsPointer: false)
                    .opacity(character.onScreen ? 1 : 0)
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

extension EnvironmentValues {
    /// False inside a tab that is not the one shown: its Yumi stop drawing until it comes back.
    @Entry var phoneTabShown = true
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
/// grown-up he looks (the Carnet draws each stage with one); nil keeps his usual look. `outfit`:
/// what he wears (the wardrobe). `paused` holds him still (a stage not reached yet, a tile of the
/// wardrobe). `mirror`: the shared Yumi whose reactions he plays too (the Placard, the wardrobe).
struct PhoneMiniYumi: View {
    var state: BotState
    var mood: YumiMood? = nil
    var growth: YumiGrowth? = nil
    var outfit: YumiOutfit? = nil
    var paused = false
    var mirror: PhoneCharacter? = nil
    @State private var engine = BotEngine()
    @Environment(\.phoneTabShown) private var tabShown

    var body: some View {
        // A tab that is not shown keeps its Yumi still: only what is on screen moves
        YumiStage(engine: engine, paused: paused || !tabShown, followsPointer: false)
            .onAppear {
                // No costume of the Mac: the companion's pieces come through the outfit
                engine.setLook(accent: .current(), costume: .none)
                if let growth { engine.setGrowth(growth) }
                if let outfit { engine.setOutfit(outfit) }
                engine.setState(state, force: true)
                if let mood { engine.setMood(mood) }
            }
            .onChange(of: growth) { _, growth in
                if let growth { engine.setGrowth(growth) }
            }
            .onChange(of: outfit) { _, outfit in
                engine.setOutfit(outfit ?? .none)
            }
            .onChange(of: state) { _, state in engine.setState(state) }
            .onChange(of: mood) { _, mood in engine.setMood(mood) }
            .onChange(of: mirror?.reaction) { _, reaction in
                guard let reaction, !paused else { return }
                if let pose = reaction.pose { engine.play(pose) }
                if let emote = reaction.emote { engine.triggerEmote(emote) }
                guard let face = reaction.mood else { return }
                engine.setMood(face)
                Task { @MainActor [engine, mood] in
                    try? await Task.sleep(for: .seconds(2.5))
                    engine.setMood(mood)
                }
            }
            .accessibilityHidden(true)
    }
}

/// Yumi as a still picture, drawn once and kept: the tiles of the wardrobe, the stages of the
/// Carnet, the cards of the memory game. Dozens of them cost one image each instead of one
/// animated engine each, so the screens scroll smoothly.
struct PhoneYumiPicture: View {
    var state: BotState = .idle
    var mood: YumiMood? = nil
    var growth: YumiGrowth = .child
    var outfit: YumiOutfit = .none

    @State private var image: UIImage?
    @Environment(\.displayScale) private var scale

    private var key: String {
        "\(state.rawValue)|\(mood?.rawValue ?? "-")|\(growth.rawValue)|\(outfit)"
    }

    var body: some View {
        GeometryReader { geo in
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                } else {
                    Color.clear
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .task(id: key + "\(Int(geo.size.width))") { draw(side: geo.size.width) }
        }
        .accessibilityHidden(true)
    }

    private func draw(side: CGFloat) {
        guard side > 0 else { return }
        let cacheKey = "\(key)|\(Int(side))|\(scale)" as NSString
        if let cached = Self.cache.object(forKey: cacheKey) {
            image = cached
            return
        }
        let renderer = ImageRenderer(content: StillYumi(mood: mood, state: state, lit: true, gaze: nil, accent: .current(),
                                                        growth: growth, outfit: outfit)
            .frame(width: side, height: side))
        renderer.scale = scale
        guard let drawn = renderer.uiImage else { return }
        Self.cache.setObject(drawn, forKey: cacheKey)
        image = drawn
    }

    @MainActor private static let cache = NSCache<NSString, UIImage>()
}
