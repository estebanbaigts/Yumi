import SwiftUI

/// The Yumi tab: the care loop (screen 1 of `design/refonte-ile/compagnon.html`). His level and
/// wallet at the top, his five needs, him with what he asks for, today's anecdote, and the four
/// things one does for him, each opening a drawer.
struct PhoneHomeView: View {
    let phone: Phone
    @State private var drawer: PhoneDrawer?
    @State private var settings = false
    @State private var talking = false

    private var game: PhoneCompanion { phone.companion }
    private var state: Companion { game.state }

    var body: some View {
        ZStack(alignment: .top) {
            PhoneTheme.background
            // Asleep, the room goes dark; the night light keeps a warm glow around him
            if state.asleep {
                Color.black.opacity(0.4).ignoresSafeArea().transition(.opacity)
                if game.nightLight {
                    RadialGradient(colors: [PhoneTheme.amber.opacity(0.22), .clear], center: .center,
                                   startRadius: u(20), endRadius: u(260))
                        .ignoresSafeArea().allowsHitTesting(false).transition(.opacity)
                }
            }
            VStack(spacing: u(10)) {
                header.phoneReveal(phone.revealed, step: 1)
                levelCard.phoneReveal(phone.revealed, step: 2)
                needs.phoneReveal(phone.revealed, step: 3)
                Spacer(minLength: 0)
                PhoneYumi(character: phone.character, size: u(150), showsRemark: true)
                Spacer(minLength: 0)
                anecdoteCard.phoneReveal(phone.revealed, step: 4)
                actions.phoneReveal(phone.revealed, step: 5)
            }
            .padding(.horizontal, u(14))
            .padding(.bottom, u(8))
            if let toast = game.toast {
                PhoneToastView(toast: toast).id(toast.id)
            }
        }
        .sheet(item: $drawer) { drawer in
            PhoneDrawerView(drawer: drawer, game: game)
                .presentationDetents([.medium, .large])
                .presentationBackground(PhoneTheme.ink)
        }
        .sheet(isPresented: $settings) { PhoneSettingsView(phone: phone) }
        .sheet(isPresented: $talking) {
            PhoneAnecdoteView(game: game)
                .presentationBackground(PhoneTheme.ink)
        }
    }

    // MARK: Top

    private var header: some View {
        HStack(spacing: u(6)) {
            Text(AppIdentity.characterName).font(.system(size: u(24), weight: .bold))
            Spacer()
            PhonePill(text: "🪙 \(state.inventory.coins)", label: loc("\(state.inventory.coins) pièces"))
            PhonePill(text: "🔥 \(state.streak.days)", label: loc("\(state.streak.days) jours d'affilée"))
            Button { settings = true } label: {
                Image(systemName: "gearshape.fill").font(.system(size: u(13), weight: .semibold))
                    .foregroundStyle(.white).frame(width: u(30), height: u(26))
                    .background(.white.opacity(0.1), in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(loc("Réglages")))
        }
        .padding(.top, u(2))
    }

    private var levelCard: some View {
        HStack(spacing: u(10)) {
            VStack(spacing: 0) {
                Text(loc("Niv.")).font(.system(size: u(9), weight: .semibold)).foregroundStyle(PhoneTheme.soft)
                Text("\(state.progress.level)").font(.system(size: u(18), weight: .heavy, design: .rounded))
            }
            .frame(width: u(40), height: u(40))
            .background(PhoneTheme.violet.opacity(0.35), in: RoundedRectangle(cornerRadius: u(11), style: .continuous))
            VStack(alignment: .leading, spacing: u(5)) {
                HStack {
                    Text(PhoneStageName.of(state.evolution.stage)).font(.system(size: u(13), weight: .semibold))
                    Spacer()
                    Text(loc("\(state.progress.xp) / \(state.progress.xpNeeded) XP"))
                        .font(.system(size: u(10), weight: .medium)).foregroundStyle(PhoneTheme.soft)
                        .monospacedDigit()
                }
                PhoneBar(value: Double(state.progress.xp) / Double(max(1, state.progress.xpNeeded)), color: PhoneTheme.violet)
                Text(nextStageLine).font(.system(size: u(10))).foregroundStyle(PhoneTheme.soft)
            }
        }
        .phoneTile()
        .accessibilityElement(children: .combine)
    }

    private var nextStageLine: String {
        let level = state.progress.level
        if level < Evolution.childLevel { return loc("Enfant au niveau \(Evolution.childLevel)") }
        if level < Evolution.teenLevel {
            let branch = state.evolution.leaning
            let share = Int((state.evolution.share(branch) * 100).rounded())
            return loc("Ado au niveau \(Evolution.teenLevel) · \(PhoneStageName.of(branch)) \(share) %")
        }
        if level < Evolution.adultLevel { return loc("Adulte au niveau \(Evolution.adultLevel)") }
        return loc("Adulte")
    }

    private var needs: some View {
        HStack(spacing: u(6)) {
            ForEach(Need.allCases, id: \.self) { need in
                PhoneNeedGauge(need: need, value: state.needs[need])
            }
        }
    }

    // MARK: Bottom

    /// Yesterday's quiz first when one waits, then today's anecdote.
    @ViewBuilder private var anecdoteCard: some View {
        let quiz = game.pendingQuiz()
        let today = state.anecdoteID.flatMap(game.catalog.anecdote) ?? game.catalog.anecdotes.first { !state.readAnecdotes.contains($0.id) }
        if let shown = quiz ?? today {
            Button { talking = true } label: {
                HStack(spacing: u(10)) {
                    Text(quiz == nil ? shown.emoji : "❓").font(.system(size: u(22)))
                        .frame(width: u(38), height: u(38))
                        .background(PhoneTheme.amber.opacity(0.18), in: RoundedRectangle(cornerRadius: u(10), style: .continuous))
                    VStack(alignment: .leading, spacing: u(2)) {
                        Text(quiz == nil ? loc("Anecdote du jour") : loc("Le quiz d'hier")).phoneEyebrow(PhoneTheme.amber)
                        Text(quiz == nil ? game.text(shown.title) : game.text(shown.quiz.question))
                            .font(.system(size: u(13), weight: .semibold)).lineLimit(1)
                    }
                    Spacer()
                    Text(badge(quiz: quiz, today: shown))
                        .font(.system(size: u(11), weight: .bold))
                        .padding(.horizontal, u(8)).frame(height: u(24))
                        .background(.white.opacity(0.1), in: Capsule())
                }
                .phoneTile(PhoneTheme.amber, padding: u(10))
            }
            .buttonStyle(.plain)
        }
    }

    private func badge(quiz: Anecdote?, today: Anecdote) -> String {
        if quiz != nil { return loc("+\(Rewards.quizXP) XP") }
        return game.hasRead(today) ? loc("Lue ✓") : loc("+\(Rewards.anecdoteXP) XP")
    }

    private var actions: some View {
        HStack(spacing: u(6)) {
            PhoneActionButton(emoji: "🍙", title: loc("Manger")) { drawer = .food }
            PhoneActionButton(emoji: "🤗", title: loc("Câlin")) { drawer = .hug }
            PhoneActionButton(emoji: "🫧", title: loc("Soins")) { drawer = .care }
            PhoneActionButton(emoji: "🎮", title: loc("Jouer")) { phone.tab = .jeux }
            PhoneActionButton(emoji: state.asleep ? "☀️" : "🌙", title: state.asleep ? loc("Réveil") : loc("Dodo")) {
                if state.asleep { game.wake() } else { drawer = .sleep }
            }
        }
    }
}

/// The names of his stages and branches.
enum PhoneStageName {
    static func of(_ stage: Stage) -> String {
        switch stage {
        case .baby: loc("Bébé")
        case .child: loc("Enfant")
        case .teen(let branch): loc("Ado \(of(branch))")
        case .adult(let branch): loc("Adulte \(of(branch))")
        }
    }

    static func of(_ branch: Branch) -> String {
        switch branch {
        case .gourmand: loc("gourmand")
        case .sportif: loc("sportif")
        case .savant: loc("savant")
        }
    }
}

// MARK: - Pieces

struct PhonePill: View {
    let text: String
    let label: String

    var body: some View {
        Text(text).font(.system(size: u(12), weight: .semibold)).monospacedDigit()
            .padding(.horizontal, u(9)).frame(height: u(26))
            .background(.white.opacity(0.08), in: Capsule())
            .accessibilityLabel(Text(label))
    }
}

struct PhoneBar: View {
    var value: Double
    var color: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.08))
                Capsule().fill(color).frame(width: geo.size.width * min(1, max(0, value)))
            }
        }
        .frame(height: u(5))
        .animation(.spring(duration: 0.5), value: value)
    }
}

struct PhoneNeedGauge: View {
    let need: Need
    let value: Double

    private var low: Bool { value < Needs.lowBelow }

    private var color: Color {
        switch need {
        case .hunger: PhoneTheme.amber
        case .sleep: PhoneTheme.blue
        case .hygiene: PhoneTheme.mint
        case .mood: PhoneTheme.pink
        case .health: PhoneTheme.coral
        }
    }

    private var title: String {
        switch need {
        case .hunger: loc("Faim")
        case .sleep: loc("Sommeil")
        case .hygiene: loc("Propreté")
        case .mood: loc("Humeur")
        case .health: loc("Santé")
        }
    }

    private var symbol: String {
        switch need {
        case .hunger: "fork.knife"
        case .sleep: "moon.zzz.fill"
        case .hygiene: "drop.fill"
        case .mood: "heart.fill"
        case .health: "cross.case.fill"
        }
    }

    var body: some View {
        VStack(spacing: u(4)) {
            Image(systemName: symbol).font(.system(size: u(11), weight: .semibold))
                .foregroundStyle(low ? PhoneTheme.refuse : color)
            Text(title).font(.system(size: u(9), weight: .semibold)).foregroundStyle(low ? .white : PhoneTheme.soft)
                .lineLimit(1).minimumScaleFactor(0.8)
            PhoneBar(value: value / 100, color: low ? PhoneTheme.refuse : color)
        }
        .padding(.vertical, u(7)).padding(.horizontal, u(5))
        .frame(maxWidth: .infinity)
        .background(PhoneTheme.ink, in: RoundedRectangle(cornerRadius: u(12), style: .continuous))
        .overlay {
            if low { RoundedRectangle(cornerRadius: u(12), style: .continuous).strokeBorder(PhoneTheme.refuse.opacity(0.5), lineWidth: 1) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(title), \(Int(value)) %"))
    }
}

struct PhoneActionButton: View {
    let emoji: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: u(3)) {
                Text(emoji).font(.system(size: u(22)))
                Text(title).font(.system(size: u(11), weight: .semibold))
            }
            .frame(maxWidth: .infinity).frame(height: u(58))
            .background(PhoneTheme.ink, in: RoundedRectangle(cornerRadius: u(16), style: .continuous))
        }
        .buttonStyle(PhonePressStyle())
    }
}

struct PhonePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

/// « +15 XP », « Niveau 4 ! »: pops at the top, then leaves.
struct PhoneToastView: View {
    let toast: PhoneToast
    @State private var shown = false

    var body: some View {
        Text(toast.text)
            .font(.system(size: u(toast.major ? 15 : 13), weight: .bold, design: .rounded))
            .foregroundStyle(toast.major ? .black : .white)
            .padding(.horizontal, u(14)).frame(height: u(toast.major ? 36 : 30))
            .background(toast.major ? AnyShapeStyle(PhoneTheme.amber) : AnyShapeStyle(PhoneTheme.violet), in: Capsule())
            .offset(y: shown ? u(48) : u(20))
            .opacity(shown ? 1 : 0)
            .allowsHitTesting(false)
            .task {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { shown = true }
                try? await Task.sleep(for: .seconds(toast.major ? 2.4 : 1.4))
                withAnimation(.easeIn(duration: 0.25)) { shown = false }
            }
            .accessibilityAddTraits(.isStaticText)
    }
}
