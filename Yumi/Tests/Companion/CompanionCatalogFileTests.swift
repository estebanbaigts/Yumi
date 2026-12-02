import Foundation
import Testing

/// The real content of the iPhone companion (Resources/companion/catalog.json): it must read,
/// and have no problem (`Catalog.problems`), before it reaches the app.
@Suite struct CompanionCatalogFileTests {
    private static let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/companion/catalog.json")

    @Test func theShippedCatalogIsClean() throws {
        let catalog = try Catalog.load(from: Data(contentsOf: Self.url))
        #expect(catalog.problems() == [])
        #expect(!catalog.anecdotes.isEmpty)
        // Every level up to the first evolution gives something
        for level in 2...Evolution.teenLevel { #expect(!catalog.rewards(at: level).isEmpty, "level \(level)") }
    }

    @Test func thereAreManyAnecdotesWithFairQuizzes() throws {
        let catalog = try Catalog.load(from: Data(contentsOf: Self.url))
        let anecdotes = catalog.anecdotes
        #expect(anecdotes.count >= 120)
        #expect(Set(anecdotes.map(\.id)).count == anecdotes.count)
        for anecdote in anecdotes {
            #expect(anecdote.quiz.answers.count == 3, "\(anecdote.id)")
            #expect(anecdote.quiz.answers.indices.contains(anecdote.quiz.correct), "\(anecdote.id)")
            // Yumi tells it in several bubbles, in both languages
            #expect(Anecdote.sentences(anecdote.text.fr).count >= 2, "\(anecdote.id) fr")
            #expect(Anecdote.sentences(anecdote.text.en).count >= 2, "\(anecdote.id) en")
        }
        // The right answer is not always in the same place
        #expect(Set(anecdotes.map(\.quiz.correct)).count == 3)
        // Two days in a row never bring the same kind of fact
        for (first, second) in zip(anecdotes, anecdotes.dropFirst()) {
            #expect(first.category != second.category, "\(first.id), \(second.id)")
        }
    }

    @Test func aNumberStaysInOneBubble() {
        #expect(Anecdote.sentences("It moves 3.8 cm a year. That is slow!") == ["It moves 3.8 cm a year.", "That is slow!"])
        #expect(Anecdote.sentences("Vraiment… Oui") == ["Vraiment…", "Oui"])
    }

    @Test func thereAreManyHugsToUnlock() throws {
        let catalog = try Catalog.load(from: Data(contentsOf: Self.url))
        #expect(catalog.hugs.count >= 20)
        #expect(Set(catalog.hugs.map(\.id)).count == catalog.hugs.count)
        #expect(Set(catalog.hugs.map(\.emoji)).count == catalog.hugs.count)
        for hug in catalog.hugs { #expect((1...50).contains(hug.level), "\(hug.id)") }
        // Some from the start, the rest spread along the way
        #expect(catalog.hugs.filter { $0.level == 1 }.count >= 3)
        #expect(Set(catalog.hugs.map(\.level)).count >= 15)
        // A hug a level announces opens at that very level
        for reward in catalog.rewards where reward.kind == .hug {
            #expect(catalog.hug(reward.id ?? "")?.level == reward.level, "\(reward.id ?? "-")")
        }
    }

    @Test func onlyThePlayableGamesShip() throws {
        let catalog = try Catalog.load(from: Data(contentsOf: Self.url))
        #expect(catalog.games.map(\.id) == ["attrape-fraises", "memory", "pop-bulles", "quiz-eclair", "suis-moi", "devine-humeur"])
        #expect(catalog.game("attrape-fraises")?.level == 1)
        #expect(catalog.game("memory")?.level == 4)
        #expect(catalog.rewards.contains { $0.kind == .game && $0.id == "memory" && $0.level == 4 })
    }

    @Test func aNewYumiCanEatAndAskForSomethingHeCanGet() throws {
        let catalog = try Catalog.load(from: Data(contentsOf: Self.url))
        // Each flavor he may crave is sold from level 1, so the first craving can be met
        for flavor in Flavor.allCases where flavor != .weird {
            #expect(catalog.foods.contains { $0.flavor == flavor && $0.level == 1 && $0.taste != .dislikes }, "\(flavor)")
        }
    }

    @Test func everyRecipeCanBeMadeFromTheShop() throws {
        let catalog = try Catalog.load(from: Data(contentsOf: Self.url))
        #expect(catalog.recipes.count >= 10)
        for recipe in catalog.recipes {
            for id in recipe.ingredients {
                let food = try #require(catalog.food(id), "\(recipe.id): \(id)")
                #expect(food.sold && food.level <= 10, "\(recipe.id): \(id)")
            }
            #expect(catalog.recipe(for: recipe.ingredients.reversed())?.id == recipe.id)
        }
        // Every dish of the kitchen comes from a recipe
        for food in catalog.foods where !food.sold {
            #expect(catalog.recipes.contains { $0.result == food.id }, "\(food.id)")
        }
    }

    @Test func everyLookIsOneTheCharacterDraws() throws {
        let catalog = try Catalog.load(from: Data(contentsOf: Self.url))
        for item in catalog.wardrobe {
            switch item.slot {
            case .head: #expect(YumiCostume(rawValue: item.look)?.onHead == true, "\(item.id)")
            case .face: #expect([.glasses, .mustache].contains(YumiCostume(rawValue: item.look)), "\(item.id)")
            case .neck: #expect(YumiNeckwear(rawValue: item.look) != nil, "\(item.id)")
            case .rim: #expect(Catalog.rimColors(item.look) != nil, "\(item.id)")
            case .body: Issue.record("\(item.id): nothing is worn on the body yet")
            }
        }
    }

    @Test func aNewPlayerCanDressHim() throws {
        let catalog = try Catalog.load(from: Data(contentsOf: Self.url))
        let buyable = catalog.wardrobe.filter { $0.level == 1 && ($0.price ?? .max) <= catalog.starter.coins }
        #expect(buyable.count >= 3)
        // A piece that cannot be bought must be given by a level
        for item in catalog.wardrobe where item.price == nil {
            #expect(catalog.rewards.contains { $0.kind == .item && $0.id == item.id }, "\(item.id)")
        }
        #expect(catalog.starter.coins == 100)
    }
}
