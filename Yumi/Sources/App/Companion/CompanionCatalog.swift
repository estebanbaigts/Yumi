import Foundation

/// A text in both languages of the app. Content is written in French first, then in English.
struct LocalizedText: Codable, Hashable, Sendable {
    var fr: String
    var en: String

    /// The text for a language code (`fr`, `en-GB`…): French for French, English otherwise.
    func text(for language: String) -> String {
        language.lowercased().hasPrefix("fr") ? fr : en
    }
}

/// What Yumi thinks of a dish. The catalog sets it; the person discovers it by feeding him.
enum Taste: String, Codable, CaseIterable, Sendable {
    case loves, likes, dislikes
}

/// The kind of a dish, which his cravings ask for (« J'ai envie de sucré »).
enum Flavor: String, Codable, CaseIterable, Sendable {
    case fruit, sweet, savory, world, drink, weird
}

struct Food: Codable, Identifiable, Hashable, Sendable {
    var id: String
    var name: LocalizedText
    var emoji: String
    var flavor: Flavor
    var taste: Taste
    /// Hunger points a portion gives back.
    var feeds: Double
    /// Its price in coins in the pantry's shop.
    var price: Int
    /// The level from which it is sold.
    var level: Int = 1
}

/// Where a piece of clothing goes. One piece per slot; the slots combine.
enum OutfitSlot: String, Codable, CaseIterable, Sendable {
    case rim, head, face, neck, body
}

enum Rarity: String, Codable, CaseIterable, Sendable {
    case common, rare, epic, legendary
}

struct WardrobeItem: Codable, Identifiable, Hashable, Sendable {
    var id: String
    var name: LocalizedText
    var slot: OutfitSlot
    var rarity: Rarity
    /// Nil: it cannot be bought, only earned (a level, a challenge).
    var price: Int?
    var level: Int = 1
}

struct Hug: Codable, Identifiable, Hashable, Sendable {
    var id: String
    var name: LocalizedText
    var emoji: String
    var level: Int = 1
}

struct Game: Codable, Identifiable, Hashable, Sendable {
    var id: String
    var name: LocalizedText
    var emoji: String
    var level: Int = 1
}

struct Quiz: Codable, Hashable, Sendable {
    var question: LocalizedText
    var answers: [LocalizedText]
    /// The index of the right answer in `answers`.
    var correct: Int
}

/// A fact of the day. Every one is checked before it ships.
struct Anecdote: Codable, Identifiable, Hashable, Sendable {
    var id: String
    var category: String
    var emoji: String
    var title: LocalizedText
    var text: LocalizedText
    var quiz: Quiz
}

/// What a level gives.
struct Reward: Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable { case coins, food, item, hug, game }
    var level: Int
    var kind: Kind
    /// The dish, piece, hug or game given; nil for coins.
    var id: String?
    /// Coins given; for a dish, the number of portions.
    var amount: Int = 0
}

/// What a new companion starts with.
struct Starter: Codable, Hashable, Sendable {
    var coins: Int
    var foods: [String: Int]
    var items: [String]
}

/// All the content of the game, read from JSON: adding a dish or an anecdote is a data change.
struct Catalog: Codable, Sendable {
    var foods: [Food]
    var wardrobe: [WardrobeItem]
    var hugs: [Hug]
    var games: [Game]
    var anecdotes: [Anecdote]
    var rewards: [Reward]
    var starter: Starter

    static func load(from data: Data) throws -> Catalog {
        try JSONDecoder().decode(Catalog.self, from: data)
    }

    func food(_ id: String) -> Food? { foods.first { $0.id == id } }
    func item(_ id: String) -> WardrobeItem? { wardrobe.first { $0.id == id } }
    func hug(_ id: String) -> Hug? { hugs.first { $0.id == id } }
    func game(_ id: String) -> Game? { games.first { $0.id == id } }
    func anecdote(_ id: String) -> Anecdote? { anecdotes.first { $0.id == id } }
    func rewards(at level: Int) -> [Reward] { rewards.filter { $0.level == level } }

    /// Everything wrong with the content, in words; empty when it can ship. Checked by the tests
    /// on the real files, so that a typo in the JSON never reaches the app.
    func problems() -> [String] {
        var problems: [String] = []
        func unique(_ ids: [String], _ kind: String) {
            var seen = Set<String>()
            for id in ids where !seen.insert(id).inserted { problems.append("\(kind) \(id) appears twice") }
        }
        unique(foods.map(\.id), "food")
        unique(wardrobe.map(\.id), "item")
        unique(hugs.map(\.id), "hug")
        unique(games.map(\.id), "game")
        unique(anecdotes.map(\.id), "anecdote")

        func translated(_ text: LocalizedText, _ place: String) {
            if text.fr.trimmingCharacters(in: .whitespaces).isEmpty { problems.append("\(place): no French") }
            if text.en.trimmingCharacters(in: .whitespaces).isEmpty { problems.append("\(place): no English") }
        }
        foods.forEach { translated($0.name, "food \($0.id)") }
        wardrobe.forEach { translated($0.name, "item \($0.id)") }
        hugs.forEach { translated($0.name, "hug \($0.id)") }
        games.forEach { translated($0.name, "game \($0.id)") }
        for anecdote in anecdotes {
            let place = "anecdote \(anecdote.id)"
            translated(anecdote.title, place)
            translated(anecdote.text, place)
            translated(anecdote.quiz.question, place + " quiz")
            anecdote.quiz.answers.forEach { translated($0, place + " answer") }
            if anecdote.quiz.answers.count < 2 { problems.append("\(place): fewer than two answers") }
            if !anecdote.quiz.answers.indices.contains(anecdote.quiz.correct) { problems.append("\(place): no right answer") }
        }

        for reward in rewards {
            let place = "reward of level \(reward.level)"
            switch reward.kind {
            case .coins: if reward.amount <= 0 { problems.append("\(place): no coins") }
            case .food: if reward.id.flatMap(food) == nil { problems.append("\(place): unknown food \(reward.id ?? "-")") }
            case .item: if reward.id.flatMap(item) == nil { problems.append("\(place): unknown item \(reward.id ?? "-")") }
            case .hug: if reward.id.flatMap(hug) == nil { problems.append("\(place): unknown hug \(reward.id ?? "-")") }
            case .game: if reward.id.flatMap(game) == nil { problems.append("\(place): unknown game \(reward.id ?? "-")") }
            }
        }
        for id in starter.foods.keys where food(id) == nil { problems.append("starter: unknown food \(id)") }
        for id in starter.items where item(id) == nil { problems.append("starter: unknown item \(id)") }
        return problems
    }
}

// The content files leave out what has a default (a level of 1, a single portion): read with
// these, a missing key takes the default instead of failing.
extension Food {
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), name: try c.decode(LocalizedText.self, forKey: .name),
                  emoji: try c.decode(String.self, forKey: .emoji), flavor: try c.decode(Flavor.self, forKey: .flavor),
                  taste: try c.decode(Taste.self, forKey: .taste), feeds: try c.decode(Double.self, forKey: .feeds),
                  price: try c.decode(Int.self, forKey: .price), level: try c.decodeIfPresent(Int.self, forKey: .level) ?? 1)
    }
}

extension WardrobeItem {
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), name: try c.decode(LocalizedText.self, forKey: .name),
                  slot: try c.decode(OutfitSlot.self, forKey: .slot), rarity: try c.decode(Rarity.self, forKey: .rarity),
                  price: try c.decodeIfPresent(Int.self, forKey: .price),
                  level: try c.decodeIfPresent(Int.self, forKey: .level) ?? 1)
    }
}

extension Hug {
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), name: try c.decode(LocalizedText.self, forKey: .name),
                  emoji: try c.decode(String.self, forKey: .emoji), level: try c.decodeIfPresent(Int.self, forKey: .level) ?? 1)
    }
}

extension Game {
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), name: try c.decode(LocalizedText.self, forKey: .name),
                  emoji: try c.decode(String.self, forKey: .emoji), level: try c.decodeIfPresent(Int.self, forKey: .level) ?? 1)
    }
}

extension Reward {
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(level: try c.decode(Int.self, forKey: .level), kind: try c.decode(Kind.self, forKey: .kind),
                  id: try c.decodeIfPresent(String.self, forKey: .id),
                  amount: try c.decodeIfPresent(Int.self, forKey: .amount) ?? 0)
    }
}
