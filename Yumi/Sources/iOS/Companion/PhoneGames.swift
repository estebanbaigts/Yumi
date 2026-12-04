import SwiftUI

/// The Jeux tab (screen 7 of `design/refonte-ile/compagnon/07-jeux.html`): Yumi and what he says
/// of playing, the challenge of the day, and the games of the catalog, each opening full screen.
struct PhoneGamesView: View {
    let phone: Phone
    @State private var playing: Game?
    @State private var bests = PhoneGameRecords.load()
    @State private var challenge = PhoneDailyChallenge.today()
    /// True once he said something since the tab opened: his words replace the tab's own line.
    @State private var heard = false

    private var game: PhoneCompanion { phone.companion }
    private var state: Companion { game.state }

    var body: some View {
        ZStack(alignment: .top) {
            PhoneTheme.background
            ScrollView {
                VStack(alignment: .leading, spacing: u(12)) {
                    header
                    yumi
                    if state.asleep { asleepCard }
                    if let strawberries = game.catalog.game(PhoneGameID.strawberries) { challengeCard(strawberries) }
                    Text(loc("Tous les jeux")).font(.system(size: u(15), weight: .bold, design: .rounded))
                        .padding(.top, u(4))
                    ForEach(game.catalog.games) { item in card(item) }
                    Text(loc("De nouveaux jeux arrivent en montant de niveau. Jouer rend Yumi joyeux, mais le fatigue un peu et lui donne faim."))
                        .font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, u(4))
                }
                .padding(.horizontal, u(14))
                .padding(.bottom, u(20))
            }
            .scrollIndicators(.hidden)
            if let toast = game.toast {
                PhoneToastView(toast: toast).id(toast.id)
            }
        }
        .onAppear {
            heard = false
            bests = PhoneGameRecords.load()
            challenge = PhoneDailyChallenge.today()
        }
        .onChange(of: phone.character.remarkID) { _, _ in heard = true }
        .fullScreenCover(item: $playing) { item in
            screen(item)
        }
    }

    // MARK: Top

    private var header: some View {
        HStack(spacing: u(6)) {
            Text(loc("Jeux")).font(.system(size: u(24), weight: .bold))
            Spacer()
            PhonePill(text: loc("Niv. \(state.progress.level)"), label: loc("Niveau \(state.progress.level)"))
            PhonePill(text: "🪙 \(state.inventory.coins)", label: loc("\(state.inventory.coins) pièces"))
        }
        .padding(.top, u(2))
    }

    private var yumi: some View {
        HStack(alignment: .bottom, spacing: u(8)) {
            PhoneMiniYumi(state: state.asleep ? .sleeping : .idle, mood: restingMood,
                          growth: PhoneCompanion.growth(state.evolution.stage),
                          outfit: game.outfit, mirror: phone.character)
                .frame(width: u(84), height: u(84))
            Text(heard && !phone.character.remark.isEmpty ? phone.character.remark : line)
                .font(.system(size: u(12.5)))
                .padding(.horizontal, u(11)).padding(.vertical, u(8))
                .frame(maxWidth: .infinity, minHeight: u(54), alignment: .leading)
                .background(.white.opacity(0.08), in: UnevenRoundedRectangle(
                    topLeadingRadius: u(16), bottomLeadingRadius: u(5), bottomTrailingRadius: u(16),
                    topTrailingRadius: u(16), style: .continuous))
                .id(phone.character.remarkID)
                .transition(.scale(scale: 0.95).combined(with: .opacity))
                .padding(.bottom, u(12))
        }
        .animation(.spring(duration: 0.3), value: phone.character.remarkID)
    }

    private var restingMood: YumiMood? {
        if state.asleep { return nil }
        if state.needs.isSulking { return .annoyed }
        return state.needs.sleep < Needs.lowBelow ? .worried : .happy
    }

    /// What he says of playing, before he says anything else.
    private var line: String {
        if state.asleep { return loc("Zzz… On jouera quand je serai réveillé.") }
        if state.needs.isSulking { return loc("Je boude… Mais une petite partie pourrait me faire changer d'avis.") }
        if state.needs.sleep < Needs.lowBelow { return loc("Je suis un peu fatigué… Une partie, pas plus.") }
        if state.craving == .play { return loc("On joue ? J'ai des fourmis dans la gelée !") }
        return loc("Choisis un jeu, je suis prêt !")
    }

    private var asleepCard: some View {
        HStack(spacing: u(10)) {
            Text("🌙").font(.system(size: u(22)))
            VStack(alignment: .leading, spacing: u(2)) {
                Text(loc("Yumi dort")).font(.system(size: u(13), weight: .semibold))
                Text(loc("Pour jouer, il faut d'abord le réveiller."))
                    .font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft)
            }
            Spacer()
            Button { game.wake() } label: {
                Text(loc("Réveiller")).font(.system(size: u(12), weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, u(12)).frame(height: u(32))
                    .background(YumiRGB(hex: 0xF4F5F8).color, in: Capsule())
            }
            .buttonStyle(PhonePressStyle())
        }
        .phoneTile(PhoneTheme.blue)
    }

    // MARK: Challenge of the day

    private func challengeCard(_ strawberries: Game) -> some View {
        let done = challenge.done
        let tint = done ? PhoneTheme.mint : PhoneTheme.coral
        return VStack(alignment: .leading, spacing: u(9)) {
            HStack {
                Text(done ? loc("Défi du jour réussi") : loc("Défi du jour")).phoneEyebrow(tint)
                Spacer()
                Text(PhoneDailyChallenge.timeLeft()).font(.system(size: u(11), weight: .semibold))
                    .foregroundStyle(PhoneTheme.soft)
            }
            HStack(spacing: u(10)) {
                Text(done ? "🏆" : strawberries.emoji).font(.system(size: u(22)))
                    .frame(width: u(40), height: u(40))
                    .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: u(12), style: .continuous))
                    .scaleEffect(done ? 1.06 : 1)
                VStack(alignment: .leading, spacing: u(2)) {
                    Text(loc("Marque au moins \(challenge.target) points"))
                        .font(.system(size: u(14), weight: .semibold))
                    Text(loc("Dans \(game.text(strawberries.name)), sur 100 points"))
                        .font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft)
                }
            }
            HStack(spacing: u(9)) {
                PhoneBar(value: Double(challenge.best) / Double(max(1, challenge.target)), color: tint)
                Text("\(min(challenge.best, challenge.target)) / \(challenge.target)")
                    .font(.system(size: u(12), weight: .bold)).monospacedDigit()
                if !done {
                    Button { open(strawberries) } label: {
                        Text(loc("Relever")).font(.system(size: u(12), weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, u(12)).frame(height: u(32))
                            .background(YumiRGB(hex: 0xF4F5F8).color, in: Capsule())
                    }
                    .buttonStyle(PhonePressStyle())
                }
            }
        }
        .padding(u(12))
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: u(18), style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: u(18), style: .continuous).strokeBorder(tint.opacity(0.32), lineWidth: 1))
        .animation(.spring(duration: 0.45), value: done)
        .accessibilityElement(children: .contain)
    }

    // MARK: The games

    private func card(_ item: Game) -> some View {
        let locked = item.level > state.progress.level
        let playable = PhoneGameID.playable(item.id)
        let best = bests[item.id]
        return Button { open(item) } label: {
            VStack(alignment: .leading, spacing: u(6)) {
                HStack(alignment: .top, spacing: u(10)) {
                    Text(item.emoji).font(.system(size: u(24)))
                        .frame(width: u(46), height: u(46))
                        .background(.white.opacity(locked ? 0.05 : 0.1), in: RoundedRectangle(cornerRadius: u(14), style: .continuous))
                        .grayscale(locked ? 1 : 0)
                        .opacity(locked ? 0.55 : 1)
                    VStack(alignment: .leading, spacing: u(4)) {
                        Text(game.text(item.name)).font(.system(size: u(14), weight: .semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        if let about = PhoneGameID.about(item.id) {
                            Text(about).font(.system(size: u(11.5))).foregroundStyle(PhoneTheme.soft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                    VStack(spacing: u(6)) {
                        action(locked: locked, playable: playable, level: item.level)
                        if let best {
                            Text(loc("Record \(best)")).font(.system(size: u(10.5), weight: .semibold))
                                .foregroundStyle(PhoneTheme.soft).monospacedDigit()
                        }
                    }
                }
                // Under the text, not beside it: the four tags never push the card off the screen
                tags.padding(.leading, u(56))
            }
            .padding(u(10))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(locked ? 0.035 : 0.06), in: RoundedRectangle(cornerRadius: u(18), style: .continuous))
            .overlay {
                if locked {
                    RoundedRectangle(cornerRadius: u(18), style: .continuous)
                        .strokeBorder(.white.opacity(0.18), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                }
            }
        }
        .buttonStyle(PhonePressStyle())
        .accessibilityHint(Text(locked ? loc("Se débloque au niveau \(item.level)") : ""))
    }

    private var tags: some View {
        VStack(alignment: .leading, spacing: u(4)) {
            HStack(spacing: u(4)) {
                tag(loc("💗 Humeur"), YumiRGB(hex: 0xFFC2EC).color)
                tag(loc("⭐ \(Rewards.gameXP)–\(Rewards.gameXP + Rewards.gameBonusXP) XP"), YumiRGB(hex: 0xFFD37A).color)
            }
            HStack(spacing: u(4)) {
                tag(loc("🪙 Pièces"), YumiRGB(hex: 0xFFE2A8).color)
                tag(loc("💤 Le fatigue"), YumiRGB(hex: 0xB9C6FF).color)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(loc("Rend Yumi joyeux, donne de l'XP et des pièces, et le fatigue un peu.")))
    }

    private func tag(_ text: String, _ color: Color) -> some View {
        Text(text).font(.system(size: u(9.5), weight: .bold)).foregroundStyle(color)
            .lineLimit(1).fixedSize()
            .padding(.horizontal, u(6)).padding(.vertical, u(3))
            .background(.white.opacity(0.07), in: Capsule())
    }

    @ViewBuilder private func action(locked: Bool, playable: Bool, level: Int) -> some View {
        if locked {
            Text(loc("🔒 Niv. \(level)")).font(.system(size: u(11.5), weight: .bold))
                .foregroundStyle(YumiRGB(hex: 0xC9CCDA).color)
                .padding(.horizontal, u(10)).frame(height: u(32))
                .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1))
        } else if !playable {
            Text(loc("Bientôt")).font(.system(size: u(11.5), weight: .bold))
                .foregroundStyle(PhoneTheme.amber)
                .padding(.horizontal, u(10)).frame(height: u(32))
                .overlay(Capsule().strokeBorder(PhoneTheme.amber.opacity(0.55), lineWidth: 1))
        } else {
            Text(loc("Jouer")).font(.system(size: u(12.5), weight: .bold))
                .foregroundStyle(.black)
                .padding(.horizontal, u(14)).frame(height: u(32))
                .background(YumiRGB(hex: 0xF4F5F8).color, in: Capsule())
        }
    }

    // MARK: Playing

    /// Opens a game, or says why it cannot be played now.
    private func open(_ item: Game) {
        if item.level > state.progress.level {
            phone.character.react(emote: .surprised, line: loc("Ce jeu arrive au niveau \(item.level). Encore un peu de patience !"))
            return
        }
        guard PhoneGameID.playable(item.id) else {
            phone.character.say(loc("Ce jeu n'est pas encore prêt. Il arrive bientôt !"))
            return
        }
        if state.asleep {
            phone.character.say(loc("Chut… je dors. Réveille-moi d'abord, et on joue."))
            return
        }
        playing = item
    }

    @ViewBuilder private func screen(_ item: Game) -> some View {
        switch item.id {
        case PhoneGameID.strawberries:
            PhoneStrawberryCatch(game: game) { score in finished(item, score: score) }
        case PhoneGameID.memory:
            PhoneFaceMemory(game: game) { score in finished(item, score: score) }
        case PhoneGameID.bubbles:
            PhonePopBubbles(game: game) { score in finished(item, score: score) }
        case PhoneGameID.quiz:
            PhoneQuickQuiz(game: game) { score in finished(item, score: score) }
        case PhoneGameID.follow:
            PhoneFollowMe(game: game) { score in finished(item, score: score) }
        case PhoneGameID.moods:
            PhoneMoodGuess(game: game) { score in finished(item, score: score) }
        default:
            Color.black.onAppear { playing = nil }
        }
    }

    /// The end of a round: the record, the challenge, then what it does to him.
    private func finished(_ item: Game, score: Int) {
        let score = min(100, max(0, score))
        PhoneGameRecords.record(score, for: item.id)
        bests = PhoneGameRecords.load()
        var met = false
        if item.id == PhoneGameID.strawberries {
            let wasDone = challenge.done
            challenge = PhoneDailyChallenge.record(score)
            met = !wasDone && challenge.done
        }
        playing = nil
        game.play(item, score: score)
        guard met else { return }
        // The challenge met: his own celebration, once his word on the round is said
        Task { @MainActor [character = phone.character] in
            try? await Task.sleep(for: .seconds(2.2))
            character.react(pose: .celebrate, emote: .proud, mood: .happy, sound: "proud",
                            line: loc("Défi du jour réussi ! On forme une sacrée équipe."))
        }
    }
}

/// The games that can be played, by their id in the catalog, and what each is about.
enum PhoneGameID {
    static let strawberries = "attrape-fraises"
    static let memory = "memory"
    static let bubbles = "pop-bulles"
    static let quiz = "quiz-eclair"
    static let follow = "suis-moi"
    static let moods = "devine-humeur"

    static func playable(_ id: String) -> Bool { [strawberries, memory, bubbles, quiz, follow, moods].contains(id) }

    static func about(_ id: String) -> String? {
        switch id {
        case strawberries: loc("Guide-le pour attraper les fruits qui tombent. Gare aux brocolis !")
        case memory: loc("Retrouve les paires de grimaces en un minimum de coups.")
        case bubbles: loc("Éclate les bulles de fruits avant qu'elles s'envolent.")
        case quiz: loc("Cinq questions rapides sur les anecdotes de Yumi.")
        case follow: loc("Rejoue la mélodie de Yumi, une note de plus à chaque tour.")
        case moods: loc("Yumi fait une tête : trouve son humeur.")
        default: nil
        }
    }
}

/// The best score of each game, kept on this iPhone.
enum PhoneGameRecords {
    static let key = "phoneBestScores"

    static func load() -> [String: Int] {
        UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]
    }

    static func record(_ score: Int, for id: String) {
        var all = load()
        guard score > all[id] ?? -1 else { return }
        all[id] = score
        UserDefaults.standard.set(all, forKey: key)
    }
}

/// The challenge of the day on Attrape-fraises: a score to reach, the same for everyone on a
/// given day, and the best score of the day so far. Met, it is only a celebration for now.
struct PhoneDailyChallenge: Equatable {
    static let key = "phoneDailyChallenge"
    static let targets = [50, 55, 60, 65, 70, 75, 80]

    var day: String
    var target: Int
    var best: Int

    var done: Bool { best >= target }

    /// The target of the day containing `date`, picked from the day itself.
    static func target(on date: Date, calendar: Calendar = .current) -> Int {
        let day = calendar.ordinality(of: .day, in: .era, for: date) ?? 0
        return targets[(day &* 7 &+ 3) % targets.count]
    }

    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func today(now: Date = Date()) -> PhoneDailyChallenge {
        let day = dayKey(now)
        let saved = UserDefaults.standard.dictionary(forKey: key)
        let best = saved?["day"] as? String == day ? saved?["best"] as? Int ?? 0 : 0
        return PhoneDailyChallenge(day: day, target: target(on: now), best: best)
    }

    /// A round of Attrape-fraises played today: the challenge, brought up to date.
    static func record(_ score: Int, now: Date = Date()) -> PhoneDailyChallenge {
        var challenge = today(now: now)
        challenge.best = max(challenge.best, score)
        UserDefaults.standard.set(["day": challenge.day, "best": challenge.best], forKey: key)
        return challenge
    }

    /// « encore 5 h », until midnight.
    static func timeLeft(now: Date = Date(), calendar: Calendar = .current) -> String {
        let midnight = calendar.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0), matchingPolicy: .nextTime)
            ?? now.addingTimeInterval(86_400)
        let minutes = max(1, Int(midnight.timeIntervalSince(now) / 60))
        return minutes >= 60 ? loc("encore \(minutes / 60) h") : loc("encore \(minutes) min")
    }
}
