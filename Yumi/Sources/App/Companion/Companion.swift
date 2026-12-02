import Foundation

/// What he asks for at the moment. Fulfilled, it brings a bonus; another one comes later.
enum Craving: Codable, Equatable, Hashable, Sendable {
    case flavor(Flavor)
    case hug
    case play
    case bath
}

enum Care: String, Codable, CaseIterable, Sendable {
    case bath, brush, hair, tissue, lotion, bandage, thermometer, medicine
}

/// What happened, for the screens to show (a toast, a jump, an evolution) and for the tests.
enum CompanionEvent: Equatable, Sendable {
    case xp(Int)
    case coins(Int)
    case levelUp(Int)
    case reward(Reward)
    case evolved(Stage)
    case discovered(food: String, taste: Taste)
    case cravingMet(Craving)
    case newCraving(Craving)
    case streak(Int)
    case wokeUp
    /// A recipe made for the first time (its id).
    case recipeFound(String)
    /// A known recipe made again (the dish made).
    case cooked(String)
    /// The ingredients made nothing: they are lost all the same.
    case cookingFailed
    case refused(Refusal)
}

enum Refusal: Equatable, Sendable {
    /// Needs a higher level.
    case locked(level: Int)
    case outOfStock
    case notEnoughCoins
    case notOwned
    case asleep
    case alreadyDone
    case unknown
}

/// The wallet and the cupboard.
struct Inventory: Codable, Equatable, Sendable {
    var coins = 0
    /// Portions of each dish.
    var foods: [String: Int] = [:]
    var items: Set<String> = []
    /// The piece worn in each slot (`OutfitSlot` raw value → item id).
    var outfit: [String: String] = [:]

    func worn(_ slot: OutfitSlot) -> String? { outfit[slot.rawValue] }
}

/// The XP and coins each action brings (the numbers of the mockups).
enum Rewards {
    static let anecdoteXP = 40, anecdoteCoins = 15
    static let quizXP = 30, quizCoins = 10
    static let lovedFoodXP = 15, foodXP = 5
    static let hugXP = 5, careXP = 5
    static let cravingXP = 20
    /// A recipe found for the first time, and the gourmand points it brings.
    static let recipeXP = 20, recipeGourmand = 3
    /// A game: from `gameXP` to `gameXP + gameBonusXP` with the score.
    static let gameXP = 10, gameBonusXP = 15
}

/// Yumi: everything the game remembers about him, and what each action does. Pure: the time, the
/// calendar, the content and the chance are given, so the same steps always give the same result.
struct Companion: Codable, Equatable, Sendable {
    static let version = 1
    var version = Companion.version

    var needs = Needs()
    var progress = Progress()
    var streak = Streak()
    var evolution = Evolution()
    var inventory = Inventory()
    /// The tastes the person discovered (food id → taste).
    var tastes: [String: Taste] = [:]
    var craving: Craving?
    /// When the next craving comes, once the last one was fulfilled.
    var nextCravingAt: Date?
    var asleep = false
    /// The last moment the needs were brought up to date.
    var lastUpdate: Date

    /// Today's anecdote, fixed for the day once picked.
    var anecdoteDay: Date?
    var anecdoteID: String?
    var readAnecdotes: [String] = []
    /// The anecdote whose quiz comes the next day, and the day it was read.
    var quizID: String?
    var quizReadOn: Date?
    var quizzesPassed = 0
    /// The recipes found in the kitchen (recipe ids, in the order found).
    var recipes: [String] = []

    init(now: Date, catalog: Catalog) {
        lastUpdate = now
        inventory.coins = catalog.starter.coins
        inventory.foods = catalog.starter.foods
        inventory.items = Set(catalog.starter.items)
    }

    // MARK: - Time

    /// Brings him up to `now`: needs, sleep, streak, cravings. Called at each opening and return.
    mutating func advance(to now: Date, calendar: Calendar = .current, random: inout some RandomNumberGenerator) -> [CompanionEvent] {
        var events: [CompanionEvent] = []
        // A clock gone back changes nothing
        let seconds = now.timeIntervalSince(lastUpdate)
        if seconds > 0 {
            needs.pass(seconds, asleep: asleep)
            lastUpdate = now
        }
        if asleep, needs.sleep >= 100 {
            asleep = false
            events.append(.wokeUp)
        }
        if streak.visit(now, calendar: calendar) { events.append(.streak(streak.days)) }
        if craving == nil, !asleep, nextCravingAt.map({ now >= $0 }) ?? true {
            let next = Self.pickCraving(&random)
            craving = next
            nextCravingAt = nil
            events.append(.newCraving(next))
        }
        return events
    }

    static func pickCraving(_ random: inout some RandomNumberGenerator) -> Craving {
        let all: [Craving] = Flavor.allCases.filter { $0 != .weird }.map { .flavor($0) } + [.hug, .play, .bath]
        return all.randomElement(using: &random) ?? .hug
    }

    /// A craving fulfilled: its bonus, and the next one in 20 to 60 minutes.
    private mutating func fulfil(_ kind: Craving, now: Date, catalog: Catalog,
                                 random: inout some RandomNumberGenerator) -> [CompanionEvent] {
        guard craving == kind else { return [] }
        craving = nil
        nextCravingAt = now.addingTimeInterval(Double(Int.random(in: 20...60, using: &random)) * 60)
        needs.mood += 10
        return [.cravingMet(kind)] + gain(xp: Rewards.cravingXP, catalog: catalog)
    }

    // MARK: - Actions

    mutating func feed(_ food: Food, now: Date, catalog: Catalog, random: inout some RandomNumberGenerator) -> [CompanionEvent] {
        if asleep { return [.refused(.asleep)] }
        guard (inventory.foods[food.id] ?? 0) > 0 else { return [.refused(.outOfStock)] }
        inventory.foods[food.id, default: 0] -= 1
        var events: [CompanionEvent] = []
        if tastes[food.id] == nil {
            tastes[food.id] = food.taste
            events.append(.discovered(food: food.id, taste: food.taste))
            // Tasting something new is what makes him a gourmand
            evolution.points.gourmand += 2
        }
        switch food.taste {
        case .loves:
            needs.hunger += food.feeds
            needs.mood += 10
        case .likes:
            needs.hunger += food.feeds
            needs.mood += 3
        case .dislikes:
            // He eats it, pulling a face
            needs.hunger += food.feeds / 2
            needs.mood -= 8
        }
        evolution.points.gourmand += 1
        events += gain(xp: food.taste == .loves ? Rewards.lovedFoodXP : Rewards.foodXP, catalog: catalog)
        if food.taste != .dislikes { events += fulfil(.flavor(food.flavor), now: now, catalog: catalog, random: &random) }
        return events
    }

    mutating func hug(_ hug: Hug, now: Date, catalog: Catalog, random: inout some RandomNumberGenerator) -> [CompanionEvent] {
        if asleep { return [.refused(.asleep)] }
        if hug.level > progress.level { return [.refused(.locked(level: hug.level))] }
        // Sulking, a hug helps even more
        needs.mood += needs.isSulking ? 14 : 8
        return gain(xp: Rewards.hugXP, catalog: catalog) + fulfil(.hug, now: now, catalog: catalog, random: &random)
    }

    mutating func care(_ care: Care, now: Date, catalog: Catalog, random: inout some RandomNumberGenerator) -> [CompanionEvent] {
        if asleep { return [.refused(.asleep)] }
        switch care {
        case .bath: needs.hygiene += 60
        case .brush:
            needs.hygiene += 20
            needs.health += 5
        case .bandage:
            needs.health += 10
            needs.mood += 5
        case .medicine:
            needs.health += 30
            needs.mood -= 5
        case .hair:
            needs.hygiene += 10
            needs.mood += 6
        case .tissue:
            needs.hygiene += 8
            needs.health += 6
        case .lotion:
            needs.hygiene += 15
            needs.mood += 4
        case .thermometer:
            // Checked: he feels looked after
            needs.health += 4
            needs.mood += 3
        }
        var events = gain(xp: Rewards.careXP, catalog: catalog)
        if care == .bath { events += fulfil(.bath, now: now, catalog: catalog, random: &random) }
        return events
    }

    /// A game played, `score` from 0 to 100.
    mutating func played(_ game: Game, score: Int, now: Date, catalog: Catalog,
                         random: inout some RandomNumberGenerator) -> [CompanionEvent] {
        if asleep { return [.refused(.asleep)] }
        if game.level > progress.level { return [.refused(.locked(level: game.level))] }
        let score = min(100, max(0, score))
        needs.mood += 10
        needs.sleep -= 8
        needs.hunger -= 5
        evolution.points.sportif += 2
        let coins = score / 5
        inventory.coins += coins
        var events: [CompanionEvent] = coins > 0 ? [.coins(coins)] : []
        events += gain(xp: Rewards.gameXP + Rewards.gameBonusXP * score / 100, catalog: catalog)
        events += fulfil(.play, now: now, catalog: catalog, random: &random)
        return events
    }

    mutating func goToSleep() -> [CompanionEvent] {
        asleep = true
        return []
    }

    mutating func wakeUp() -> [CompanionEvent] {
        guard asleep else { return [] }
        asleep = false
        return [.wokeUp]
    }

    // MARK: - Anecdotes

    /// Today's anecdote: the first one not read yet, the same all day long. Nil once all are read.
    mutating func anecdoteOfTheDay(now: Date, calendar: Calendar = .current, catalog: Catalog) -> Anecdote? {
        let today = calendar.startOfDay(for: now)
        if anecdoteDay == today, let id = anecdoteID, let anecdote = catalog.anecdote(id) { return anecdote }
        guard let next = catalog.anecdotes.first(where: { !readAnecdotes.contains($0.id) }) else { return nil }
        anecdoteDay = today
        anecdoteID = next.id
        return next
    }

    /// Today's anecdote read to the end: its reward, once, and its quiz tomorrow.
    mutating func read(_ anecdote: Anecdote, now: Date, calendar: Calendar = .current, catalog: Catalog) -> [CompanionEvent] {
        guard !readAnecdotes.contains(anecdote.id) else { return [.refused(.alreadyDone)] }
        readAnecdotes.append(anecdote.id)
        quizID = anecdote.id
        quizReadOn = calendar.startOfDay(for: now)
        evolution.points.savant += 2
        inventory.coins += Rewards.anecdoteCoins
        return [.coins(Rewards.anecdoteCoins)] + gain(xp: Rewards.anecdoteXP, catalog: catalog)
    }

    /// The quiz waiting: the one of an anecdote read on an earlier day.
    func pendingQuiz(now: Date, calendar: Calendar = .current, catalog: Catalog) -> Anecdote? {
        guard let id = quizID, let readOn = quizReadOn, calendar.startOfDay(for: now) > readOn else { return nil }
        return catalog.anecdote(id)
    }

    /// The answer to the quiz waiting. Right or wrong, the quiz is over.
    mutating func answerQuiz(_ choice: Int, now: Date, calendar: Calendar = .current, catalog: Catalog) -> [CompanionEvent] {
        guard let anecdote = pendingQuiz(now: now, calendar: calendar, catalog: catalog) else { return [.refused(.unknown)] }
        quizID = nil
        quizReadOn = nil
        guard choice == anecdote.quiz.correct else { return [] }
        quizzesPassed += 1
        evolution.points.savant += 2
        inventory.coins += Rewards.quizCoins
        return [.coins(Rewards.quizCoins)] + gain(xp: Rewards.quizXP, catalog: catalog)
    }

    // MARK: - Kitchen

    /// Two or three portions put in the pot (a dish may be given twice). They are used up whatever
    /// happens; when they make a recipe, a portion of its dish comes out, and the first time the
    /// recipe joins the book.
    mutating func cook(_ ingredients: [String], now: Date, catalog: Catalog,
                       random: inout some RandomNumberGenerator) -> [CompanionEvent] {
        if asleep { return [.refused(.asleep)] }
        guard (2...3).contains(ingredients.count) else { return [.refused(.unknown)] }
        let needed = Dictionary(ingredients.map { ($0, 1) }, uniquingKeysWith: +)
        // Every portion must be there before anything is used
        for (id, count) in needed where (inventory.foods[id] ?? 0) < count { return [.refused(.outOfStock)] }
        for (id, count) in needed { inventory.foods[id, default: 0] -= count }
        guard let recipe = catalog.recipe(for: ingredients) else { return [.cookingFailed] }
        inventory.foods[recipe.result, default: 0] += 1
        guard !recipes.contains(recipe.id) else { return [.cooked(recipe.result)] }
        recipes.append(recipe.id)
        evolution.points.gourmand += Rewards.recipeGourmand
        return [.recipeFound(recipe.id)] + gain(xp: Rewards.recipeXP, catalog: catalog)
    }

    // MARK: - Shop and wardrobe

    mutating func buy(food: Food) -> [CompanionEvent] {
        // A dish of the kitchen is only made, never bought
        guard food.sold else { return [.refused(.unknown)] }
        if food.level > progress.level { return [.refused(.locked(level: food.level))] }
        guard inventory.coins >= food.price else { return [.refused(.notEnoughCoins)] }
        inventory.coins -= food.price
        inventory.foods[food.id, default: 0] += 1
        return [.coins(-food.price)]
    }

    mutating func buy(item: WardrobeItem) -> [CompanionEvent] {
        guard !inventory.items.contains(item.id) else { return [.refused(.alreadyDone)] }
        if item.level > progress.level { return [.refused(.locked(level: item.level))] }
        guard let price = item.price else { return [.refused(.unknown)] }
        guard inventory.coins >= price else { return [.refused(.notEnoughCoins)] }
        inventory.coins -= price
        inventory.items.insert(item.id)
        return [.coins(-price)]
    }

    /// Puts a piece on, in its slot; nil takes the slot off.
    mutating func wear(_ item: WardrobeItem) -> [CompanionEvent] {
        guard inventory.items.contains(item.id) else { return [.refused(.notOwned)] }
        inventory.outfit[item.slot.rawValue] = item.id
        return []
    }

    mutating func takeOff(_ slot: OutfitSlot) {
        inventory.outfit[slot.rawValue] = nil
    }

    // MARK: - XP

    /// XP won: the levels it reaches, their rewards, and the evolution they bring.
    private mutating func gain(xp: Int, catalog: Catalog) -> [CompanionEvent] {
        var events: [CompanionEvent] = [.xp(xp)]
        for level in progress.gain(xp) {
            events.append(.levelUp(level))
            for reward in catalog.rewards(at: level) {
                give(reward)
                events.append(.reward(reward))
            }
            if let stage = evolution.update(level: level) { events.append(.evolved(stage)) }
        }
        return events
    }

    private mutating func give(_ reward: Reward) {
        switch reward.kind {
        case .coins: inventory.coins += reward.amount
        case .food: if let id = reward.id { inventory.foods[id, default: 0] += max(1, reward.amount) }
        case .item: if let id = reward.id { inventory.items.insert(id) }
        // Hugs and games open with the level itself
        case .hug, .game: break
        }
    }
}

// Read by hand so that a Yumi saved by an earlier version, without the keys added since (the
// recipes), still opens.
extension Companion {
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        needs = try c.decode(Needs.self, forKey: .needs)
        progress = try c.decode(Progress.self, forKey: .progress)
        streak = try c.decode(Streak.self, forKey: .streak)
        evolution = try c.decode(Evolution.self, forKey: .evolution)
        inventory = try c.decode(Inventory.self, forKey: .inventory)
        tastes = try c.decode([String: Taste].self, forKey: .tastes)
        craving = try c.decodeIfPresent(Craving.self, forKey: .craving)
        nextCravingAt = try c.decodeIfPresent(Date.self, forKey: .nextCravingAt)
        asleep = try c.decode(Bool.self, forKey: .asleep)
        lastUpdate = try c.decode(Date.self, forKey: .lastUpdate)
        anecdoteDay = try c.decodeIfPresent(Date.self, forKey: .anecdoteDay)
        anecdoteID = try c.decodeIfPresent(String.self, forKey: .anecdoteID)
        readAnecdotes = try c.decode([String].self, forKey: .readAnecdotes)
        quizID = try c.decodeIfPresent(String.self, forKey: .quizID)
        quizReadOn = try c.decodeIfPresent(Date.self, forKey: .quizReadOn)
        quizzesPassed = try c.decode(Int.self, forKey: .quizzesPassed)
        recipes = try c.decodeIfPresent([String].self, forKey: .recipes) ?? []
    }
}

/// A generator that gives the same numbers for the same seed: the tests, and the films.
struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    /// SplitMix64.
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
