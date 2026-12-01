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

    @Test func aNewYumiCanEatAndAskForSomethingHeCanGet() throws {
        let catalog = try Catalog.load(from: Data(contentsOf: Self.url))
        // Each flavor he may crave is sold from level 1, so the first craving can be met
        for flavor in Flavor.allCases where flavor != .weird {
            #expect(catalog.foods.contains { $0.flavor == flavor && $0.level == 1 && $0.taste != .dislikes }, "\(flavor)")
        }
    }
}
