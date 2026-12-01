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
    /// False for a dish only made in the kitchen: the shop never shows it.
    var sold: Bool = true
}

/// A dish invented in the kitchen: two or three ingredients, in any order, give one portion of
/// `result`. The same ingredient may be needed twice.
struct Recipe: Codable, Identifiable, Hashable, Sendable {
    var id: String
    /// Two or three food ids; the order does not matter, an id may repeat.
    var ingredients: [String]
    /// The food id made.
    var result: String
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
    /// What it draws. Head and face: a `YumiCostume` raw value; neck: a `YumiNeckwear` raw value;
    /// rim: three hex colours joined by "-" (`3FE0FF-7B5CFF-FF4DD2`).
    var look: String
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

    /// The story, one sentence per bubble: a cut after « . », « ! », « ? » or « … » followed by a
    /// space or the end, so « 3.8 » or « 42.195 » stay whole.
    static func sentences(_ text: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        let characters = Array(text)
        for (index, character) in characters.enumerated() {
            current.append(character)
            let next = characters.indices.contains(index + 1) ? characters[index + 1] : nil
            if ".!?…".contains(character), next.map({ $0.isWhitespace }) ?? true {
                let sentence = current.trimmingCharacters(in: .whitespaces)
                if !sentence.isEmpty { sentences.append(sentence) }
                current = ""
            }
        }
        let rest = current.trimmingCharacters(in: .whitespaces)
        if !rest.isEmpty { sentences.append(rest) }
        return sentences
    }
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
    /// What the kitchen can make.
    var recipes: [Recipe] = []

    static func load(from data: Data) throws -> Catalog {
        try JSONDecoder().decode(Catalog.self, from: data)
    }

    func food(_ id: String) -> Food? { foods.first { $0.id == id } }
    func item(_ id: String) -> WardrobeItem? { wardrobe.first { $0.id == id } }
    func hug(_ id: String) -> Hug? { hugs.first { $0.id == id } }
    func game(_ id: String) -> Game? { games.first { $0.id == id } }
    func anecdote(_ id: String) -> Anecdote? { anecdotes.first { $0.id == id } }
    func rewards(at level: Int) -> [Reward] { rewards.filter { $0.level == level } }
    func recipe(_ id: String) -> Recipe? { recipes.first { $0.id == id } }

    /// The recipe these ingredients make, whatever their order (each one counted as many times as
    /// it is given). Nil: they make nothing.
    func recipe(for ingredients: [String]) -> Recipe? {
        let given = ingredients.sorted()
        return recipes.first { $0.ingredients.sorted() == given }
    }

    /// The three colours of a rim look (`3FE0FF-7B5CFF-FF4DD2`), or nil when it is not one.
    static func rimColors(_ look: String) -> [UInt32]? {
        let parts = look.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        let colors = parts.compactMap { part -> UInt32? in
            guard part.count == 6, part.allSatisfy(\.isHexDigit) else { return nil }
            return UInt32(part, radix: 16)
        }
        return colors.count == 3 ? colors : nil
    }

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
        unique(recipes.map(\.id), "recipe")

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
        for item in wardrobe {
            let place = "item \(item.id)"
            switch item.slot {
            case .rim:
                if Self.rimColors(item.look) == nil { problems.append("\(place): look \(item.look) is not three hex colours") }
            case .head, .face, .neck, .body:
                if item.look.isEmpty || !item.look.allSatisfy({ $0.isASCII && $0.isLetter }) {
                    problems.append("\(place): look \(item.look) is not a name")
                }
            }
        }

        var made = Set<[String]>()
        for recipe in recipes {
            let place = "recipe \(recipe.id)"
            if !(2...3).contains(recipe.ingredients.count) { problems.append("\(place): needs 2 or 3 ingredients") }
            for id in recipe.ingredients where food(id) == nil { problems.append("\(place): unknown ingredient \(id)") }
            if let result = food(recipe.result) {
                if result.sold { problems.append("\(place): \(result.id) is sold, it should only be cooked") }
            } else {
                problems.append("\(place): unknown result \(recipe.result)")
            }
            if !made.insert(recipe.ingredients.sorted()).inserted { problems.append("\(place): same ingredients as another recipe") }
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
                  price: try c.decode(Int.self, forKey: .price), level: try c.decodeIfPresent(Int.self, forKey: .level) ?? 1,
                  sold: try c.decodeIfPresent(Bool.self, forKey: .sold) ?? true)
    }
}

extension WardrobeItem {
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id), name: try c.decode(LocalizedText.self, forKey: .name),
                  slot: try c.decode(OutfitSlot.self, forKey: .slot), look: try c.decode(String.self, forKey: .look),
                  rarity: try c.decode(Rarity.self, forKey: .rarity),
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

extension Catalog {
    init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(foods: try c.decode([Food].self, forKey: .foods), wardrobe: try c.decode([WardrobeItem].self, forKey: .wardrobe),
                  hugs: try c.decode([Hug].self, forKey: .hugs), games: try c.decode([Game].self, forKey: .games),
                  anecdotes: try c.decode([Anecdote].self, forKey: .anecdotes), rewards: try c.decode([Reward].self, forKey: .rewards),
                  starter: try c.decode(Starter.self, forKey: .starter),
                  recipes: try c.decodeIfPresent([Recipe].self, forKey: .recipes) ?? [])
    }
}
