import SwiftUI

/// The Carnet tab: his level, the tree of his evolutions, the path of the levels with what each
/// one gives, how to earn XP and a few numbers (screens 3 and 4 of
/// `design/refonte-ile/compagnon.html`).
struct PhoneJournalView: View {
    let phone: Phone

    private var game: PhoneCompanion { phone.companion }
    private var state: Companion { game.state }

    var body: some View {
        ZStack(alignment: .top) {
            PhoneTheme.background
            ScrollView {
                VStack(alignment: .leading, spacing: u(12)) {
                    Text(loc("Carnet")).font(.system(size: u(24), weight: .bold)).padding(.top, u(2))
                    summary
                    section(loc("Évolutions"))
                    PhoneEvolutionTree(game: game)
                    PhoneBranchCard(evolution: state.evolution)
                    evolutionButtons
                    section(loc("Le chemin des niveaux"))
                    PhoneLevelPath(game: game)
                    section(loc("Comment gagner de l'XP"))
                    PhoneXPSources()
                    section(loc("Statistiques"))
                    stats
                }
                .padding(.horizontal, u(14))
                .padding(.bottom, u(20))
            }
            .scrollIndicators(.hidden)
            // Under the status bar the cards fade out instead of running into the clock
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: u(16))
                    Color.black
                }
            }
        }
    }

    private func section(_ title: String) -> some View {
        Text(title).phoneEyebrow(PhoneTheme.soft).padding(.top, u(8)).accessibilityAddTraits(.isHeader)
    }

    // MARK: Top

    private var summary: some View {
        let progress = state.progress
        return HStack(spacing: u(10)) {
            VStack(spacing: 0) {
                Text(loc("Niv.")).font(.system(size: u(9), weight: .semibold)).foregroundStyle(PhoneTheme.soft)
                Text("\(progress.level)").font(.system(size: u(18), weight: .heavy, design: .rounded))
            }
            .frame(width: u(40), height: u(40))
            .background(PhoneTheme.violet.opacity(0.35), in: RoundedRectangle(cornerRadius: u(11), style: .continuous))
            VStack(alignment: .leading, spacing: u(5)) {
                HStack {
                    Text(PhoneStageName.of(state.evolution.stage)).font(.system(size: u(14), weight: .semibold))
                    Spacer()
                    PhonePill(text: "🪙 \(state.inventory.coins)", label: loc("\(state.inventory.coins) pièces"))
                }
                PhoneBar(value: Double(progress.xp) / Double(max(1, progress.xpNeeded)), color: PhoneTheme.violet)
                HStack {
                    Text(loc("\(progress.xp) / \(progress.xpNeeded) XP")).monospacedDigit()
                    Spacer()
                    Text(loc("encore \(progress.xpNeeded - progress.xp) XP")).monospacedDigit()
                }
                .font(.system(size: u(10), weight: .medium)).foregroundStyle(PhoneTheme.soft)
            }
        }
        .phoneTile()
        .accessibilityElement(children: .combine)
    }

    // MARK: Evolution

    @ViewBuilder private var evolutionButtons: some View {
        VStack(spacing: u(8)) {
            if game.hasEvolved {
                Button { game.replayEvolution() } label: {
                    Label(loc("Revoir mon évolution"), systemImage: "sparkles")
                        .font(.system(size: u(13), weight: .semibold))
                        .frame(maxWidth: .infinity).frame(height: u(40))
                        .background(PhoneTheme.amber.opacity(0.16), in: Capsule())
                        .foregroundStyle(PhoneTheme.amber)
                }
                .buttonStyle(PhonePressStyle())
            }
            #if DEBUG
            Button { game.previewEvolution() } label: {
                Text(loc("Aperçu de l'évolution"))
                    .font(.system(size: u(11), weight: .medium)).foregroundStyle(PhoneTheme.dim)
                    .frame(maxWidth: .infinity).frame(height: u(28))
            }
            .buttonStyle(.plain)
            #endif
        }
    }

    // MARK: Numbers

    private var stats: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: u(8)), GridItem(.flexible(), spacing: u(8))], spacing: u(8)) {
            stat("📖", "\(state.readAnecdotes.count)", loc("anecdotes lues"))
            stat("❓", "\(state.quizzesPassed)", loc("quiz réussis"))
            stat("🔥", "\(state.streak.best)", loc("jours d'affilée, son record"))
            stat("🍽️", "\(state.tastes.count) / \(game.catalog.foods.count)", loc("plats goûtés"))
        }
    }

    private func stat(_ emoji: String, _ value: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: u(3)) {
            Text(emoji).font(.system(size: u(18)))
            Text(value).font(.system(size: u(20), weight: .heavy, design: .rounded)).monospacedDigit()
            Text(title).font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft).lineLimit(2)
        }
        .phoneTile()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The tree

/// Bébé → Enfant → Ado (three branches) → Adulte, each stage drawn by a real little Yumi: the past
/// ones as they were, his own lit up, the ones to come as dim silhouettes.
struct PhoneEvolutionTree: View {
    let game: PhoneCompanion

    private var evolution: Evolution { game.state.evolution }
    private var level: Int { game.state.progress.level }

    /// The teen's branch: the chosen one, or the one he leans to for now.
    private var branch: Branch {
        switch evolution.stage {
        case .teen(let chosen), .adult(let chosen): chosen
        default: evolution.leaning
        }
    }

    private var chosen: Bool {
        switch evolution.stage {
        case .teen, .adult: true
        default: false
        }
    }

    /// 0 baby, 1 child, 2 teen, 3 adult.
    private var rank: Int {
        switch evolution.stage {
        case .baby: 0
        case .child: 1
        case .teen: 2
        case .adult: 3
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            row(rank: 0, stage: .baby, level: 1)
            link(reached: rank >= 1)
            row(rank: 1, stage: .child, level: Evolution.childLevel)
            link(reached: rank >= 2)
            teens
            link(reached: rank >= 3)
            row(rank: 3, stage: .adult(branch), level: Evolution.adultLevel)
        }
    }

    private func link(reached: Bool) -> some View {
        Capsule()
            .fill(reached ? AnyShapeStyle(PhoneTheme.rim) : AnyShapeStyle(Color.white.opacity(0.12)))
            .frame(width: 3, height: u(14))
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    private func status(rank stageRank: Int, level stageLevel: Int) -> (text: String, color: Color) {
        if stageRank < rank { return (loc("✓ Passé"), PhoneTheme.mint) }
        if stageRank == rank { return (loc("Tu es ici"), PhoneTheme.amber) }
        let left = stageLevel - level
        return (left == 1 ? loc("encore 1 niveau") : loc("encore \(left) niveaux"), PhoneTheme.dim)
    }

    private func row(rank stageRank: Int, stage: Stage, level stageLevel: Int) -> some View {
        let current = stageRank == rank
        let future = stageRank > rank
        let status = status(rank: stageRank, level: stageLevel)
        return HStack(spacing: u(12)) {
            PhoneStageYumi(stage: stage, future: future, size: u(56))
            VStack(alignment: .leading, spacing: u(2)) {
                Text(stageRank == 3 && !chosen ? loc("Adulte") : PhoneStageName.of(stage))
                    .font(.system(size: u(15), weight: .bold))
                    .foregroundStyle(future ? PhoneTheme.soft : .white)
                Text(loc("Niveau \(stageLevel)"))
                    .font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft)
            }
            Spacer()
            Text(status.text).font(.system(size: u(11), weight: .bold)).foregroundStyle(status.color)
                .lineLimit(1).fixedSize()
        }
        .phoneTile(current ? PhoneTheme.amber : nil, padding: u(10))
        .accessibilityElement(children: .combine)
    }

    private var teens: some View {
        let current = rank == 2
        let status = status(rank: 2, level: Evolution.teenLevel)
        return VStack(alignment: .leading, spacing: u(8)) {
            HStack {
                Text(loc("Ado")).font(.system(size: u(15), weight: .bold))
                    .foregroundStyle(rank < 2 ? PhoneTheme.soft : .white)
                Text(loc("Niveau \(Evolution.teenLevel)")).font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft)
                Spacer()
                Text(status.text).font(.system(size: u(11), weight: .bold)).foregroundStyle(status.color)
            }
            HStack(spacing: u(6)) {
                ForEach(Branch.allCases, id: \.self) { option in
                    let picked = option == branch
                    VStack(spacing: u(3)) {
                        // Before he is a teen, all three are still to come; then only his own is lit
                        PhoneStageYumi(stage: .teen(option), future: !chosen || !picked, size: u(52))
                        Text(PhoneStageName.of(option).capitalized(with: AppLanguage.locale))
                            .font(.system(size: u(11), weight: .semibold))
                            .foregroundStyle(picked ? .white : PhoneTheme.soft)
                        Text(chosen ? (picked ? loc("Choisie") : " ") : (picked ? loc("En tête") : " "))
                            .font(.system(size: u(9), weight: .bold))
                            .foregroundStyle(chosen ? PhoneTheme.mint : PhoneTheme.amber)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, u(6))
                    .background(picked ? Color.white.opacity(0.06) : .clear,
                                in: RoundedRectangle(cornerRadius: u(14), style: .continuous))
                }
            }
        }
        .phoneTile(current ? PhoneTheme.amber : nil, padding: u(10))
        .accessibilityElement(children: .combine)
    }
}

/// A stage drawn by a little Yumi of its own. A stage to come is a dim silhouette, held still.
struct PhoneStageYumi: View {
    let stage: Stage
    var future = false
    var size: CGFloat

    var body: some View {
        PhoneMiniYumi(state: .idle, growth: PhoneCompanion.growth(stage), paused: future)
            .frame(width: size, height: size)
            .colorMultiply(future ? Color(white: 0.3) : .white)
            .opacity(future ? 0.55 : 1)
            .saturation(future ? 0 : 1)
    }
}

// MARK: - The branches

/// The share of each branch, what raises it, and the one he leans to; once he is a teen, the one
/// he took.
struct PhoneBranchCard: View {
    let evolution: Evolution

    private var chosen: Branch? {
        switch evolution.stage {
        case .teen(let branch), .adult(let branch): branch
        default: nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: u(10)) {
            if let chosen {
                Text(loc("Sa branche est choisie")).font(.system(size: u(14), weight: .bold))
                Text(loc("Au niveau \(Evolution.teenLevel), il est devenu un ado \(PhoneStageName.of(chosen)). Il gardera sa branche une fois adulte."))
                    .font(.system(size: u(12))).foregroundStyle(PhoneTheme.soft)
            } else {
                Text(loc("Sa branche dépend de toi")).font(.system(size: u(14), weight: .bold))
                Text(loc("Au niveau \(Evolution.teenLevel), il devient ado. Sa branche dépend de la façon dont tu t'occupes de lui d'ici là : tout peut encore changer."))
                    .font(.system(size: u(12))).foregroundStyle(PhoneTheme.soft)
            }
            ForEach(Branch.allCases, id: \.self) { branch in
                bar(branch)
            }
        }
        .phoneTile()
    }

    private func bar(_ branch: Branch) -> some View {
        let share = evolution.share(branch)
        let marked = chosen.map { $0 == branch } ?? (evolution.leaning == branch)
        let dimmed = chosen != nil && !marked
        return VStack(alignment: .leading, spacing: u(4)) {
            HStack(spacing: u(6)) {
                Text(emoji(branch))
                Text(PhoneStageName.of(branch).capitalized(with: AppLanguage.locale))
                    .font(.system(size: u(13), weight: .semibold))
                if marked {
                    Text(chosen == nil ? loc("En tête") : loc("Choisie"))
                        .font(.system(size: u(9), weight: .bold)).foregroundStyle(.black)
                        .padding(.horizontal, u(6)).frame(height: u(16))
                        .background(chosen == nil ? PhoneTheme.amber : PhoneTheme.mint, in: Capsule())
                }
                Spacer()
                Text("\(Int((share * 100).rounded())) %").font(.system(size: u(12), weight: .bold)).monospacedDigit()
            }
            PhoneBar(value: share, color: color(branch))
            Text(raisedBy(branch)).font(.system(size: u(10))).foregroundStyle(PhoneTheme.soft)
        }
        .opacity(dimmed ? 0.45 : 1)
        .accessibilityElement(children: .combine)
    }

    private func emoji(_ branch: Branch) -> String {
        switch branch {
        case .gourmand: "🍰"
        case .sportif: "⚽"
        case .savant: "💡"
        }
    }

    private func color(_ branch: Branch) -> Color {
        switch branch {
        case .gourmand: PhoneTheme.amber
        case .sportif: PhoneTheme.mint
        case .savant: PhoneTheme.blue
        }
    }

    private func raisedBy(_ branch: Branch) -> String {
        switch branch {
        case .gourmand: loc("Monte avec : les plats variés")
        case .sportif: loc("Monte avec : les jeux")
        case .savant: loc("Monte avec : les anecdotes et les quiz")
        }
    }
}

// MARK: - The path of the levels

/// One row per level, with what it gives: the ones he has, his own, the ones ahead. Levels 10, 25
/// and 50 bring an evolution.
struct PhoneLevelPath: View {
    let game: PhoneCompanion

    private var level: Int { game.state.progress.level }
    /// Up to 30, and a little further once he gets close.
    private var last: Int { min(Evolution.adultLevel, max(30, level + 5)) }

    var body: some View {
        LazyVStack(spacing: u(6)) {
            ForEach(1...last, id: \.self) { step in
                row(step)
            }
        }
    }

    private func row(_ step: Int) -> some View {
        let obtained = step < level
        let current = step == level
        let rewards = game.catalog.rewards(at: step)
        let evolution = evolutionName(step)
        return HStack(alignment: .center, spacing: u(10)) {
            ZStack {
                Circle().fill(current ? AnyShapeStyle(PhoneTheme.rim) : AnyShapeStyle(Color.white.opacity(obtained ? 0.12 : 0.06)))
                if obtained {
                    Image(systemName: "checkmark").font(.system(size: u(11), weight: .bold)).foregroundStyle(PhoneTheme.mint)
                } else {
                    Text("\(step)").font(.system(size: u(12), weight: .heavy, design: .rounded))
                        .foregroundStyle(current ? .white : PhoneTheme.soft)
                }
            }
            .frame(width: u(30), height: u(30))
            VStack(alignment: .leading, spacing: u(3)) {
                HStack(spacing: u(6)) {
                    Text(loc("Niveau \(step)")).font(.system(size: u(12), weight: .semibold))
                        .foregroundStyle(obtained ? PhoneTheme.soft : .white)
                    if current {
                        Text(loc("Tu es ici")).font(.system(size: u(9), weight: .bold)).foregroundStyle(PhoneTheme.amber)
                    }
                }
                if let evolution {
                    Text("✨ " + loc("Évolution : \(evolution)"))
                        .font(.system(size: u(11), weight: .bold)).foregroundStyle(PhoneTheme.amber)
                }
                ForEach(Array(rewards.enumerated()), id: \.offset) { _, reward in
                    Text(label(reward)).font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft)
                }
                if rewards.isEmpty, evolution == nil, step == 1 {
                    Text(loc("Le début de l'aventure")).font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft)
                }
            }
            Spacer(minLength: 0)
        }
        .phoneTile(current ? PhoneTheme.violet : (evolution != nil ? PhoneTheme.amber : nil), padding: u(9))
        .opacity(obtained ? 0.7 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(obtained ? loc("Obtenu") : (current ? loc("Tu es ici") : "")))
    }

    private func evolutionName(_ step: Int) -> String? {
        switch step {
        case Evolution.childLevel: loc("Enfant")
        case Evolution.teenLevel: loc("Ado")
        case Evolution.adultLevel: loc("Adulte")
        default: nil
        }
    }

    private func label(_ reward: Reward) -> String {
        let catalog = game.catalog
        switch reward.kind {
        case .coins:
            return "🪙 " + loc("\(reward.amount) pièces")
        case .food:
            guard let food = reward.id.flatMap(catalog.food) else { return "🍽️" }
            let name = "\(food.emoji) \(game.text(food.name))"
            return reward.amount > 1 ? "\(name) ×\(reward.amount)" : name
        case .item:
            return "🎁 " + (reward.id.flatMap(catalog.item).map { game.text($0.name) } ?? loc("Une tenue"))
        case .hug:
            return reward.id.flatMap(catalog.hug).map { "\($0.emoji) \(game.text($0.name))" } ?? "🤗"
        case .game:
            return reward.id.flatMap(catalog.game).map { "\($0.emoji) \(game.text($0.name))" } ?? "🎮"
        }
    }
}

// MARK: - XP

/// What each thing done with him brings (`Rewards`).
struct PhoneXPSources: View {
    var body: some View {
        VStack(spacing: 0) {
            row("📖", loc("Lire l'anecdote du jour"), loc("+\(Rewards.anecdoteXP) XP"), coins: Rewards.anecdoteCoins)
            row("❓", loc("Réussir le quiz du lendemain"), loc("+\(Rewards.quizXP) XP"), coins: Rewards.quizCoins)
            row("😋", loc("Un plat qu'il adore"), loc("+\(Rewards.lovedFoodXP) XP"))
            row("🍙", loc("Un autre plat"), loc("+\(Rewards.foodXP) XP"))
            row("🤗", loc("Un câlin"), loc("+\(Rewards.hugXP) XP"))
            row("🫧", loc("Un soin"), loc("+\(Rewards.careXP) XP"))
            row("🎮", loc("Une partie de jeu"), loc("+\(Rewards.gameXP) à \(Rewards.gameXP + Rewards.gameBonusXP) XP"))
            row("⭐", loc("Une envie satisfaite"), loc("+\(Rewards.cravingXP) XP"), last: true)
        }
        .phoneTile(padding: u(4))
    }

    private func row(_ emoji: String, _ title: String, _ xp: String, coins: Int = 0, last: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: u(10)) {
                Text(emoji).font(.system(size: u(16))).frame(width: u(26))
                Text(title).font(.system(size: u(12)))
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(xp).font(.system(size: u(12), weight: .bold)).foregroundStyle(PhoneTheme.violet)
                    if coins > 0 {
                        Text("+\(coins) 🪙").font(.system(size: u(10), weight: .semibold)).foregroundStyle(PhoneTheme.amber)
                    }
                }
                .monospacedDigit()
            }
            .padding(.horizontal, u(8)).padding(.vertical, u(8))
            if !last { Divider().overlay(Color.white.opacity(0.06)).padding(.leading, u(42)) }
        }
        .accessibilityElement(children: .combine)
    }
}
