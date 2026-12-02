import Foundation
import Observation
import SwiftUI

/// The game on the iPhone: Yumi's state (`Companion`), kept in a file, brought up to date at each
/// return and every minute, and turned into what he does and says on screen.
@MainActor
@Observable
final class PhoneCompanion {
    private(set) var state: Companion
    let catalog: Catalog
    /// The last thing worth a toast (« +15 XP », « Niveau 4 ! »), with an id so that each pops.
    private(set) var toast: PhoneToast?
    /// The evolution to celebrate full screen (`PhoneEvolutionMoment`), until the person closes it.
    private(set) var evolving: PhoneEvolving?

    @ObservationIgnored private let store: CompanionStore?
    @ObservationIgnored private var random = SystemRandomNumberGenerator()
    @ObservationIgnored private weak var character: PhoneCharacter?
    @ObservationIgnored private var clock: Task<Void, Never>?
    /// What he said of the last dish gone wrong, for the kitchen to show it too.
    @ObservationIgnored private var failedLine = ""

    init(studio: Bool, character: PhoneCharacter) {
        self.character = character
        catalog = Self.loadCatalog()
        let now = Date()
        // Filming: a new Yumi each time, never saved
        if studio {
            store = nil
            state = Companion(now: now, catalog: catalog)
        } else {
            let store = CompanionStore(url: AppIdentity.supportDirectory.appendingPathComponent("companion.json"))
            self.store = store
            state = store.loadOrStart(now: now, catalog: catalog)
        }
        refresh()
    }

    private static func loadCatalog() -> Catalog {
        let empty = Catalog(foods: [], wardrobe: [], hugs: [], games: [], anecdotes: [], rewards: [],
                            starter: Starter(coins: 0, foods: [:], items: []))
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json", subdirectory: "companion"),
              let data = try? Data(contentsOf: url) else { return empty }
        return (try? Catalog.load(from: data)) ?? empty
    }

    // MARK: - Time

    /// While the app is in front: brought up to date every minute.
    func setActive(_ active: Bool) {
        clock?.cancel()
        clock = nil
        guard active else {
            // Going to the background: the widgets take over with what he is now
            if store != nil { PhoneWidgetPublisher.publish(self, force: true) }
            return
        }
        refresh()
        clock = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                self?.refresh()
            }
        }
    }

    func refresh() {
        let events = state.advance(to: Date(), random: &random)
        handle(events, quiet: false)
        save()
    }

    // MARK: - Actions

    func feed(_ food: Food) {
        // A dish he knows: his usual face for it. A new one is discovered in `handle`.
        if !state.asleep, (state.inventory.foods[food.id] ?? 0) > 0, let taste = state.tastes[food.id] {
            switch taste {
            case .loves: character?.react(pose: .jump, emote: .love, mood: .happy, sound: "eat-love", line: loc("Miam !"))
            case .likes: character?.react(pose: .pop, emote: .happy, sound: "eat-like")
            case .dislikes: character?.react(pose: .shake, emote: .annoyed, mood: .annoyed, sound: "eat-dislike", line: loc("Encore ça ? Bon…"))
            }
        }
        act { $0.feed(food, now: Date(), catalog: catalog, random: &random) }
    }
    // His own reaction first: a craving met or a new level then speaks over it
    func hug(_ hug: Hug) {
        guard hug.level <= state.progress.level else {
            act { $0.hug(hug, now: Date(), catalog: catalog, random: &random) }
            return
        }
        // His face depends on the hug and on how he feels (`PhoneHugReactions`); asleep, he only
        // mumbles, and nothing changes in the game.
        let reaction = PhoneHugReactions.reaction(to: hug, needs: state.needs, asleep: state.asleep)
        character?.react(pose: reaction.pose, emote: reaction.emote, mood: reaction.mood, sound: reaction.sound, line: reaction.line)
        guard !state.asleep else { return }
        act { $0.hug(hug, now: Date(), catalog: catalog, random: &random) }
    }

    /// A round played, `score` from 0 to 100: his word on it first, by how it went, then what
    /// the game gives (XP, coins, a craving met, a new level speak over it).
    func play(_ game: Game, score: Int) {
        if !state.asleep, game.level <= state.progress.level { reactToGame(score: min(100, max(0, score))) }
        act { $0.played(game, score: score, now: Date(), catalog: catalog, random: &random) }
    }
    func care(_ care: Care) {
        if !state.asleep { reactToCare(care) }
        act { $0.care(care, now: Date(), catalog: catalog, random: &random) }
    }
    func buy(_ food: Food) {
        let before = state.inventory.coins
        act { $0.buy(food: food) }
        if state.inventory.coins < before { SoundEngine.shared.play("buy") }
    }

    // MARK: - Kitchen

    /// Two or three dishes in the pot: a new recipe, a dish he already knows how to make, or a
    /// dish gone wrong. The ingredients are used up in every case (`Companion.cook`).
    @discardableResult
    func cook(_ ingredients: [Food]) -> PhoneCooked {
        let events = act { $0.cook(ingredients.map(\.id), now: Date(), catalog: catalog, random: &random) }
        for event in events {
            switch event {
            case .recipeFound(let id):
                if let recipe = catalog.recipes.first(where: { $0.id == id }), let dish = catalog.food(recipe.result) {
                    return .discovered(recipe, dish)
                }
            case .cooked(let id):
                if let dish = catalog.food(id) { return .known(dish) }
            case .cookingFailed: return .failed(failedLine)
            case .refused(let refusal): return .refused(refusal)
            default: break
            }
        }
        return .refused(.unknown)
    }

    /// The recipe whose result is `food`, once found.
    func foundRecipe(making food: Food) -> Recipe? {
        catalog.recipes.first { $0.result == food.id && state.recipes.contains($0.id) }
    }

    /// What he says of a dish gone wrong.
    private static var failedLines: [String] {
        [loc("Ça, c'est un yaourt raté. Ou un fromage débutant."),
         loc("Je crois que la marmite a fait un câlin trop fort à tout ça."),
         loc("Hmm… On va dire que c'est de l'art moderne."),
         loc("Ça fait des bulles. Ce n'est pas censé faire des bulles."),
         loc("Une nouvelle couleur vient d'être inventée. Pas une nouvelle recette.")]
    }

    // MARK: - Wardrobe

    /// What he wears, piece by piece, as the character draws it.
    var outfit: YumiOutfit {
        Self.outfit(of: state.inventory.outfit.values.compactMap(catalog.item))
    }

    /// The outfit made of `items`, one per slot (the last one wins).
    static func outfit(of items: [WardrobeItem]) -> YumiOutfit {
        var outfit = YumiOutfit.none
        for item in items {
            switch item.slot {
            case .head: if let costume = YumiCostume(rawValue: item.look), costume.onHead { outfit.head = costume }
            case .face: if let costume = YumiCostume(rawValue: item.look), costume == .glasses || costume == .mustache { outfit.face = costume }
            case .neck: if let neck = YumiNeckwear(rawValue: item.look) { outfit.neck = neck }
            case .rim: if let rim = rim(item.look) { outfit.rim = rim }
            case .body: break
            }
        }
        return outfit
    }

    /// A rim look, « 3FE0FF-7B5CFF-FF4DD2 »: its three colours.
    static func rim(_ look: String) -> [UInt32]? {
        let stops = look.split(separator: "-").compactMap { UInt32($0, radix: 16) }
        return stops.count == 3 ? stops : nil
    }

    func owns(_ item: WardrobeItem) -> Bool { state.inventory.items.contains(item.id) }
    func wears(_ item: WardrobeItem) -> Bool { state.inventory.worn(item.slot) == item.id }

    /// Puts a piece on, and he says what he thinks of it.
    func wear(_ item: WardrobeItem) {
        let events = act { $0.wear(item) }
        guard events.isEmpty, !state.asleep else { return }
        let (pose, emote, line): (YumiPose, BotEmote, String) = switch item.slot {
        case .rim: (.celebrate, .proud, [loc("Regarde comme je brille !"), loc("Cette lueur, c'est tout moi.")].randomElement() ?? "")
        case .head: (.jump, .happy, [loc("Ça me va bien, non ?"), loc("Je ne l'enlève plus jamais.")].randomElement() ?? "")
        case .face: (.boing, .wink, [loc("Alors, j'ai l'air de quoi ?"), loc("Très chic. Je sais.")].randomElement() ?? "")
        case .neck: (.pop, .love, [loc("Tout doux autour du cou."), loc("Prêt pour le défilé !")].randomElement() ?? "")
        case .body: (.stretch, .proud, loc("Une tenue rien que pour moi !"))
        }
        character?.react(pose: pose, emote: emote, mood: .happy, sound: "wear", line: line)
    }

    func takeOff(_ slot: OutfitSlot) {
        act { $0.takeOff(slot); return [] }
        if !state.asleep { character?.react(pose: .pop, sound: "flip", line: loc("Hop, enlevé.")) }
    }

    /// Everything off at once.
    func takeOffAll() {
        guard !state.inventory.outfit.isEmpty else { return }
        act { companion in
            OutfitSlot.allCases.forEach { companion.takeOff($0) }
            return []
        }
        if !state.asleep { character?.react(pose: .shake, emote: .wink, sound: "spin", line: loc("Retour au naturel !")) }
    }

    /// Buys a piece and puts it on at once. False when it could not be bought.
    @discardableResult
    func buy(_ item: WardrobeItem) -> Bool {
        act { $0.buy(item: item) }
        guard owns(item) else { return false }
        SoundEngine.shared.play("buy")
        wear(item)
        return true
    }

    /// A piece too dear for now: he says how many coins are missing.
    func missing(_ coins: Int) {
        let line = coins == 1 ? loc("Il manque encore une pièce. On joue pour la gagner ?")
                              : loc("Il manque encore \(coins) pièces. On joue pour en gagner ?")
        character?.react(emote: .surprised, line: line)
    }

    /// A piece that cannot be had yet: he says how it comes.
    func explain(_ item: WardrobeItem) {
        if item.price == nil {
            character?.say(loc("Cette pièce ne s'achète pas : on la gagne en montant de niveau."))
        } else {
            character?.say(loc("Cette pièce arrive au niveau \(item.level). J'ai hâte !"))
        }
    }

    /// While he is being put to bed (a lullaby or a story playing): the buttons wait.
    private(set) var fallingAsleep = false
    /// The night light stays on while he sleeps, when chosen.
    private(set) var nightLight = UserDefaults.standard.bool(forKey: "phoneNightLight") {
        didSet { UserDefaults.standard.set(nightLight, forKey: "phoneNightLight") }
    }

    /// Bedtime, three ways: a lullaby he hums, a little story he tells, or the night light on.
    func sleep(_ mode: PhoneSleepMode) {
        guard !state.asleep, !fallingAsleep else { return }
        fallingAsleep = true
        Task { @MainActor [weak self] in
            guard let self else { return }
            switch mode {
            case .lullaby:
                for line in PhoneBedtime.lullaby() {
                    self.character?.react(pose: .dip, emote: .yawn, sound: "lullaby", line: line)
                    try? await Task.sleep(for: .seconds(2.6))
                }
            case .story:
                for line in PhoneBedtime.story() {
                    self.character?.react(emote: .wink, line: line)
                    try? await Task.sleep(for: .seconds(3))
                }
                self.character?.react(emote: .yawn, sound: "yawn", line: loc("Fin… Bonne nuit."))
                try? await Task.sleep(for: .seconds(1.8))
            case .nightLight:
                self.nightLight = true
                self.character?.react(emote: .love, sound: "sleep", line: loc("Merci pour la veilleuse. Je n'ai plus peur du noir."))
                try? await Task.sleep(for: .seconds(2.2))
            }
            if mode != .nightLight { self.nightLight = false }
            self.fallingAsleep = false
            self.act { $0.goToSleep() }
        }
    }

    func wake() {
        guard state.asleep else { return }
        nightLight = false
        act { $0.wakeUp() }
    }

    /// Today's anecdote (picked once a day).
    func anecdoteOfTheDay() -> Anecdote? {
        let anecdote = state.anecdoteOfTheDay(now: Date(), catalog: catalog)
        save()
        return anecdote
    }

    func read(_ anecdote: Anecdote) { act { $0.read(anecdote, now: Date(), catalog: catalog) } }

    func hasRead(_ anecdote: Anecdote) -> Bool { state.readAnecdotes.contains(anecdote.id) }

    /// Yesterday's quiz, when one is waiting.
    func pendingQuiz() -> Anecdote? { state.pendingQuiz(now: Date(), catalog: catalog) }

    /// The answer to the quiz waiting. True when it is right.
    func answerQuiz(_ choice: Int) -> Bool {
        let right = pendingQuiz().map { $0.quiz.correct == choice } ?? false
        act { $0.answerQuiz(choice, now: Date(), catalog: catalog) }
        if right {
            character?.react(pose: .celebrate, emote: .proud, mood: .happy, sound: "wish", line: loc("Tu as bien retenu !"))
        }
        return right
    }

    // MARK: - Evolution

    /// How a stage of the game looks on the character.
    static func growth(_ stage: Stage) -> YumiGrowth {
        switch stage {
        case .baby: .baby
        case .child: .child
        case .teen(.gourmand): .teenGourmand
        case .teen(.sportif): .teenSportif
        case .teen(.savant): .teenSavant
        case .adult(.gourmand): .adultGourmand
        case .adult(.sportif): .adultSportif
        case .adult(.savant): .adultSavant
        }
    }

    /// The stage he grew from to reach `stage`.
    static func previous(of stage: Stage) -> Stage {
        switch stage {
        case .baby, .child: .baby
        case .teen: .child
        case .adult(let branch): .teen(branch)
        }
    }

    /// The stage after `stage`, the branch he leans to for the teen.
    func next(after stage: Stage) -> Stage {
        switch stage {
        case .baby: .child
        case .child: .teen(state.evolution.leaning)
        case .teen(let branch), .adult(let branch): .adult(branch)
        }
    }

    /// True once he evolved at least once.
    var hasEvolved: Bool { state.evolution.stage != .baby }

    /// The Carnet's « Revoir mon évolution »: his last evolution, played again.
    func replayEvolution() {
        let stage = state.evolution.stage
        guard stage != .baby else { return }
        evolving = PhoneEvolving(from: Self.previous(of: stage), to: stage, id: (evolving?.id ?? 0) + 1)
    }

    #if DEBUG
    /// The next evolution, played without changing the game, to check the moment.
    func previewEvolution() {
        let stage = state.evolution.stage
        evolving = PhoneEvolving(from: stage, to: next(after: stage), id: (evolving?.id ?? 0) + 1)
    }
    #endif

    func endEvolution() { evolving = nil }

    @discardableResult
    private func act(_ action: (inout Companion) -> [CompanionEvent]) -> [CompanionEvent] {
        let events = action(&state)
        handle(events, quiet: true)
        save()
        return events
    }

    private func save() {
        try? store?.save(state)
    }

    // MARK: - What he shows

    func text(_ localized: LocalizedText) -> String { localized.text(for: AppLanguage.current) }

    /// The words of his current craving, shown in his bubble.
    var cravingLine: String? {
        guard let craving = state.craving, !state.asleep else { return nil }
        return switch craving {
        case .flavor(.fruit): loc("J'ai envie d'un fruit…")
        case .flavor(.sweet): loc("J'ai envie de sucré…")
        case .flavor(.savory): loc("J'ai envie de salé…")
        case .flavor(.world): loc("J'ai envie d'un plat d'ailleurs…")
        case .flavor(.drink): loc("J'ai soif…")
        case .flavor(.weird): loc("J'ai envie d'un truc bizarre…")
        case .hug: loc("Un câlin ?")
        case .play: loc("On joue ?")
        case .bath: loc("Je me sens tout collant… Un bain ?")
        }
    }

    /// What he says when tapped: his craving first, then what he feels.
    /// What needs saying first when tapped: his craving and what he lacks.
    private var urgentLines: [String] {
        if state.asleep { return [] }
        var lines: [String] = []
        if let cravingLine { lines.append(cravingLine) }
        for need in state.needs.low {
            let line: String = switch need {
            case .hunger: loc("J'ai faim…")
            case .sleep: loc("Je tombe de sommeil…")
            case .hygiene: loc("Je ne sens pas très bon, là.")
            case .mood: loc("Je m'ennuie un peu…")
            case .health: loc("Je ne me sens pas bien…")
            }
            lines.append(line)
        }
        return lines
    }

    /// Everything else he may say, from the moment and the game: picked at random, never one of
    /// the last few again (`PhoneCharacter`).
    private var chatter: [String] {
        if state.asleep { return [loc("Zzz…"), loc("Mmh… encore cinq minutes…"), loc("Zzz… des fraises… Zzz…")] }
        var lines = PhoneChatter.always
        lines += PhoneChatter.forHour(Calendar.current.component(.hour, from: Date()))
        if state.streak.days >= 2 { lines.append(loc("\(state.streak.days) jours d'affilée ensemble ! On est une super équipe.")) }
        if let anecdote = state.anecdoteID.flatMap(catalog.anecdote), !state.readAnecdotes.contains(anecdote.id) {
            lines.append(loc("J'ai une anecdote toute fraîche pour toi. Elle parle de… non, je ne dis rien !"))
        }
        if pendingQuiz() != nil { lines.append(loc("Tu te souviens de l'anecdote d'hier ? J'ai une question…")) }
        if state.needs.mood > 80 { lines += [loc("Je suis de super bonne humeur !"), loc("Aujourd'hui, tout est rigolo.")] }
        if !state.recipes.isEmpty { lines.append(loc("On cuisine quelque chose ensemble ? J'ai faim d'idées.")) }
        if !state.inventory.outfit.isEmpty { lines.append(loc("Tu as vu ma tenue ? Je suis trop stylé.")) }
        switch state.evolution.stage {
        case .baby: lines += [loc("Un jour, je serai grand. Enfin, un peu plus grand."), loc("Areuh ! Non, je rigole, je sais parler.")]
        case .child: lines += [loc("J'ai grandi, tu as remarqué ?"), loc("Quand je serai ado, je serai comment, à ton avis ?")]
        case .teen(.gourmand), .adult(.gourmand): lines.append(loc("Je pense à un gâteau. Je pense souvent à un gâteau."))
        case .teen(.sportif), .adult(.sportif): lines.append(loc("Une petite partie ? Je suis en pleine forme !"))
        case .teen(.savant), .adult(.savant): lines.append(loc("Pose-moi une question, je sais plein de choses."))
        }
        return lines
    }

    /// The face he keeps: sulking, unwell, or himself.
    private var restingMood: YumiMood? {
        if state.needs.isSulking { return .annoyed }
        if !state.needs.low.isEmpty { return .worried }
        return nil
    }

    /// `quiet`: the person just did something and he reacted; his next lines wait for a tap.
    private func handle(_ events: [CompanionEvent], quiet: Bool) {
        var xp = 0
        var coins = 0
        var big: String?
        for event in events {
            switch event {
            case .xp(let amount): xp += amount
            case .coins(let amount): coins += amount
            case .levelUp(let level):
                big = loc("Niveau \(level) !")
                character?.react(pose: .celebrate, emote: .proud, mood: .happy, sound: "levelup", line: loc("Niveau \(level) ! Je grandis !"))
            case .reward(let reward):
                if let line = rewardLine(reward) { big = (big.map { $0 + " " } ?? "") + line }
            case .evolved(let stage):
                evolving = PhoneEvolving(from: Self.previous(of: stage), to: stage, id: (evolving?.id ?? 0) + 1)
                character?.react(pose: .celebrate, emote: .love, mood: .happy, sound: "evolve", line: loc("Regarde-moi, j'ai changé !"))
            case .discovered(_, let taste):
                switch taste {
                case .loves: character?.react(pose: .celebrate, emote: .love, mood: .happy, sound: "eat-love", line: loc("Miam ! J'adore ça !"))
                case .likes: character?.react(pose: .jump, emote: .happy, mood: .happy, sound: "discover", line: loc("Pas mal du tout."))
                case .dislikes: character?.react(pose: .shake, emote: .annoyed, mood: .annoyed, sound: "eat-hate", line: loc("Beurk… Note-le quelque part : je n'aime pas ça."))
                }
            case .cravingMet:
                character?.react(pose: .celebrate, emote: .love, mood: .happy, sound: "wish", line: loc("C'est exactement ce que je voulais !"))
            case .newCraving: break
            case .streak(let days):
                if days > 1 { big = loc("\(days) jours d'affilée !") }
            case .wokeUp:
                nightLight = false
                character?.react(pose: .stretch, emote: .yawn, sound: "wake", line: loc("Bien dormi !"))
            case .recipeFound(let id):
                let dish = catalog.recipes.first { $0.id == id }.flatMap { catalog.food($0.result) }
                let name = dish.map { "\($0.emoji) \(text($0.name))" } ?? ""
                big = (big.map { $0 + " " } ?? "") + loc("Nouvelle recette : \(name) !")
                character?.react(pose: .celebrate, emote: .proud, mood: .happy, sound: "recipe",
                                 line: loc("Nouvelle recette ! Je suis un génie. Toi aussi, un peu."))
            case .cooked(let id):
                let name = catalog.food(id).map { text($0.name) } ?? ""
                character?.react(pose: .jump, emote: .happy, mood: .happy, sound: "cooked", line: loc("Et voilà : \(name) ! Cette recette, je la connais par cœur."))
            case .cookingFailed:
                failedLine = Self.failedLines.randomElement() ?? ""
                character?.react(pose: .shake, emote: .surprised, mood: .surprised, sound: "cook-fail", line: failedLine)
            case .refused(let refusal): refused(refusal)
            }
        }
        let parts = [xp > 0 ? loc("+\(xp) XP") : nil, coins > 0 ? loc("+\(coins) pièces") : nil].compactMap { $0 }
        if let big { show(big, major: true) } else if !parts.isEmpty { show(parts.joined(separator: " · "), major: false) }
        character?.reflect(asleep: state.asleep, mood: restingMood)
        character?.engine.setGrowth(Self.growth(state.evolution.stage))
        character?.engine.setOutfit(outfit)
        character?.setLines(urgent: urgentLines, chatter: chatter, quiet: quiet)
        // Filming: a Yumi of the moment, never shown on the widgets
        if store != nil { PhoneWidgetPublisher.publish(self) }
    }

    private func rewardLine(_ reward: Reward) -> String? {
        switch reward.kind {
        case .coins: loc("+\(reward.amount) pièces")
        case .food: reward.id.flatMap(catalog.food).map { "\($0.emoji) \(text($0.name))" }
        case .item: reward.id.flatMap(catalog.item).map { "🎁 \(text($0.name))" }
        case .hug: reward.id.flatMap(catalog.hug).map { "\($0.emoji) \(text($0.name))" }
        case .game: reward.id.flatMap(catalog.game).map { "\($0.emoji) \(text($0.name))" }
        }
    }

    private func refused(_ refusal: Refusal) {
        switch refusal {
        case .asleep: character?.say(loc("Chut… je dors."))
        case .outOfStock: character?.react(emote: .surprised, line: loc("Il n'y en a plus…"))
        case .notEnoughCoins: show(loc("Pas assez de pièces"), major: false)
        case .locked(let level): show(loc("Au niveau \(level)"), major: false)
        case .notOwned, .alreadyDone, .unknown: break
        }
    }

    private func reactToGame(score: Int) {
        switch score {
        case 80...:
            character?.react(pose: .celebrate, emote: .proud, mood: .happy, sound: "win",
                             line: [loc("Quel score ! On forme une équipe de champions."), loc("Waouh ! Tu assures à ce jeu. Et moi aussi, un peu.")].randomElement() ?? "")
        case 50..<80:
            character?.react(pose: .jump, emote: .happy, mood: .happy, sound: "end-ok",
                             line: [loc("Bien joué ! On en refait une ?"), loc("Pas mal du tout ! Je me suis bien amusé.")].randomElement() ?? "")
        case 20..<50:
            character?.react(pose: .boing, emote: .wink, sound: "end-ok",
                             line: [loc("Pas facile, hein ? La prochaine sera la bonne."), loc("On s'entraîne encore un peu, et on va tout casser.")].randomElement() ?? "")
        default:
            character?.react(pose: .shake, emote: .surprised, sound: "hug-grumpy",
                             line: [loc("Oups… Ce n'était pas notre jour. On recommence ?"), loc("Le score, on s'en fiche : on a joué ensemble !")].randomElement() ?? "")
        }
    }

    private func reactToCare(_ care: Care) {
        switch care {
        case .bath: character?.react(pose: .shake, emote: .happy, mood: .happy, sound: "bath", line: loc("Glou glou… Tout propre !"))
        case .brush: character?.react(pose: .boing, emote: .wink, sound: "brush", line: loc("Des dents qui brillent !"))
        case .bandage: character?.react(pose: .dip, emote: .love, sound: "bandage", line: loc("Merci, ça va mieux."))
        case .medicine: character?.react(pose: .shake, emote: .annoyed, mood: .annoyed, sound: "medicine", line: loc("Bleurgh… C'est pour mon bien, je sais."))
        case .hair:
            character?.react(pose: .boing, emote: .wink, mood: .happy, sound: "hair",
                             line: [loc("Ma mèche est parfaite. Comme moi."), loc("Coiffé, prêt pour une séance photo !")].randomElement() ?? "")
        case .tissue: character?.react(pose: .shake, emote: .surprised, sound: "tissue", line: loc("Pfffrt ! Ah, ça va mieux."))
        case .lotion: character?.react(pose: .squash, emote: .love, mood: .happy, sound: "lotion", line: loc("Tout doux, tout lisse…"))
        case .thermometer:
            let line = state.needs.health < 50 ? loc("Un peu chaud… Je vais me reposer.") : loc("Trente-sept degrés : je suis en pleine forme !")
            character?.react(pose: .dip, emote: .wink, sound: "thermometer", line: line)
        }
    }

    private func show(_ text: String, major: Bool) {
        toast = PhoneToast(text: text, major: major, id: (toast?.id ?? 0) + 1)
    }
}

/// An evolution to celebrate: the look he leaves and the one he takes.
struct PhoneEvolving: Equatable, Identifiable {
    var from: Stage
    var to: Stage
    var id: Int
}

/// What came out of the pot.
enum PhoneCooked: Equatable {
    /// A recipe found for the first time, and the dish it makes.
    case discovered(Recipe, Food)
    /// A dish he already knew how to make.
    case known(Food)
    /// Nothing good, with his line about it.
    case failed(String)
    case refused(Refusal)
}

struct PhoneToast: Equatable {
    var text: String
    var major: Bool
    var id: Int
}
