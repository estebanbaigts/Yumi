import Foundation
import Testing

// The iPhone companion's model (docs/plan-compagnon-iphone.md, step 2).

private let paris: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
    return calendar
}()

/// 1 December 2026 in Paris.
private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    paris.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func text(_ fr: String, _ en: String) -> LocalizedText { LocalizedText(fr: fr, en: en) }

private let fraise = Food(id: "fraise", name: text("Fraise", "Strawberry"), emoji: "🍓", flavor: .fruit, taste: .loves, feeds: 15, price: 8)
private let gateau = Food(id: "gateau", name: text("Gâteau", "Cake"), emoji: "🍰", flavor: .sweet, taste: .likes, feeds: 25, price: 20)
private let brocoli = Food(id: "brocoli", name: text("Brocoli", "Broccoli"), emoji: "🥦", flavor: .savory, taste: .dislikes, feeds: 20, price: 5)
private let bonnet = WardrobeItem(id: "bonnet", name: text("Bonnet", "Beanie"), slot: .head, look: "beanie", rarity: .common, price: 60)
private let couronne = WardrobeItem(id: "couronne", name: text("Couronne", "Crown"), slot: .head, look: "crown", rarity: .legendary, price: nil, level: 30)

private let pieuvre = Anecdote(
    id: "pieuvre", category: "animaux", emoji: "🐙",
    title: text("La pieuvre a trois cœurs", "The octopus has three hearts"),
    text: text("Deux cœurs pour les branchies, un pour le corps.", "Two hearts for the gills, one for the body."),
    quiz: Quiz(question: text("Combien de cœurs a une pieuvre ?", "How many hearts does an octopus have?"),
               answers: [text("Un", "One"), text("Trois", "Three")], correct: 1))
private let lune = Anecdote(
    id: "lune", category: "espace", emoji: "🌕",
    title: text("La Lune s'éloigne", "The Moon is drifting away"),
    text: text("D'environ 3,8 cm par an.", "By about 3.8 cm a year."),
    quiz: Quiz(question: text("De combien par an ?", "By how much a year?"),
               answers: [text("3,8 cm", "3.8 cm"), text("3,8 m", "3.8 m")], correct: 0))

private let catalog = Catalog(
    foods: [fraise, gateau, brocoli],
    wardrobe: [bonnet, couronne],
    hugs: [Hug(id: "chatouilles", name: text("Chatouilles", "Tickles"), emoji: "🤭"),
           Hug(id: "tourner", name: text("Faire tourner", "Spin"), emoji: "🌀", level: 18)],
    games: [Game(id: "attrape-fraises", name: text("Attrape-fraises", "Strawberry catch"), emoji: "🍓"),
            Game(id: "memory", name: text("Memory", "Memory"), emoji: "🃏", level: 12)],
    anecdotes: [pieuvre, lune],
    rewards: [Reward(level: 2, kind: .coins, amount: 50),
              Reward(level: 3, kind: .item, id: "bonnet"),
              Reward(level: 4, kind: .food, id: "gateau", amount: 2)],
    starter: Starter(coins: 100, foods: ["fraise": 3, "brocoli": 1], items: []))

private func fresh(_ now: Date = at(1, 9)) -> Companion { Companion(now: now, catalog: catalog) }

@Suite struct CompanionNeedsTests {
    @Test func needsGoDownWithTimeAwake() {
        var needs = Needs()
        needs.pass(10 * 3600, asleep: false)
        #expect(needs.hunger == 40)
        #expect(needs.sleep == 50)
        #expect(needs.hygiene == 55)
        #expect(needs.mood == 50)
        #expect(needs.health == 100)
    }

    @Test func heNeverGoesBelowTheFloors() {
        var needs = Needs()
        needs.pass(30 * 24 * 3600, asleep: false)
        #expect(needs.hunger == 0)
        #expect(needs.mood == 0)
        #expect(needs.health == Needs.healthFloor)
        #expect(needs.isSulking)
        #expect(needs.low.first == .hunger || needs.low.first == .sleep || needs.low.first == .hygiene || needs.low.first == .mood)
    }

    @Test func dirtyForTooLongHeFallsIll() {
        var dirty = Needs(hunger: 90, sleep: 90, hygiene: 10, mood: 90, health: 100)
        dirty.pass(4 * 3600, asleep: false)
        #expect(dirty.health < 100)
    }

    @Test func wellLookedAfterHeHeals() {
        var needs = Needs(hunger: 100, sleep: 100, hygiene: 100, mood: 100, health: 60)
        needs.pass(4 * 3600, asleep: false)
        #expect(needs.health == 62)
    }

    @Test func sleepingRestsHim() {
        var needs = Needs(hunger: 80, sleep: 20, hygiene: 80, mood: 50, health: 100)
        needs.pass(4 * 3600, asleep: true)
        #expect(needs.sleep == 68)
        #expect(needs.mood == 50)
        #expect(needs.hunger == 72)
    }

    @Test func aNeedStaysWithinItsBounds() {
        var needs = Needs(hunger: 98, sleep: 3, hygiene: 80, mood: 95, health: 25)
        needs.mood += 10
        needs.hunger += 15
        needs.sleep -= 8
        needs.health -= 30
        #expect(needs.mood == 100)
        #expect(needs.hunger == 100)
        #expect(needs.sleep == 0)
        #expect(needs.health == Needs.healthFloor)
    }
}

@Suite struct CompanionProgressTests {
    @Test func levelFourteenAsksFiveHundred() {
        #expect(Progress.xpNeeded(forLevel: 1) == 110)
        #expect(Progress.xpNeeded(forLevel: 14) == 500)
    }

    @Test func aBigGainCrossesSeveralLevels() {
        var progress = Progress()
        #expect(progress.gain(110 + 140 + 10) == [2, 3])
        #expect(progress.level == 3)
        #expect(progress.xp == 10)
        #expect(progress.totalXP == 260)
        #expect(progress.gain(0) == [])
    }

    @Test func theStreakCountsDaysInARow() {
        var streak = Streak()
        let first = streak.visit(at(1, 9), calendar: paris)
        let sameDay = streak.visit(at(1, 23, 59), calendar: paris)
        #expect(first && !sameDay)
        // Just after midnight in Paris: a new day
        let nextDay = streak.visit(at(2, 0, 1), calendar: paris)
        #expect(nextDay)
        #expect(streak.days == 2)
        // A missed day starts again at 1, the best is kept
        let afterGap = streak.visit(at(4, 10), calendar: paris)
        #expect(afterGap)
        #expect(streak.days == 1)
        #expect(streak.best == 2)
        // A clock gone back counts nothing
        let backwards = streak.visit(at(3, 10), calendar: paris)
        #expect(!backwards)
        #expect(streak.days == 1)
    }

    @Test func heEvolvesAtTenTwentyFiveAndFifty() {
        var evolution = Evolution()
        evolution.points = BranchPoints(gourmand: 3, sportif: 9, savant: 1)
        #expect(evolution.update(level: 9) == nil)
        #expect(evolution.update(level: 10) == .child)
        #expect(evolution.update(level: 25) == .teen(.sportif))
        // The branch is chosen once: more food later does not change the teen, nor the adult
        evolution.points.gourmand = 100
        #expect(evolution.update(level: 30) == nil)
        #expect(evolution.update(level: 50) == .adult(.sportif))
    }

    @Test func aTieGoesToTheFirstBranch() {
        var evolution = Evolution()
        #expect(evolution.leaning == .gourmand)
        #expect(abs(evolution.share(.savant) - 1.0 / 3) < 0.0001)
        evolution.points = BranchPoints(gourmand: 2, sportif: 5, savant: 5)
        #expect(evolution.leaning == .sportif)
        #expect(evolution.share(.sportif) == 5.0 / 12)
    }
}

@Suite struct CompanionActionsTests {
    @Test func aNewYumiHasTheStarterAndACraving() {
        var yumi = fresh()
        var random = SeededGenerator(seed: 1)
        #expect(yumi.inventory.coins == 100)
        #expect(yumi.inventory.foods["fraise"] == 3)
        let events = yumi.advance(to: at(1, 9), calendar: paris, random: &random)
        #expect(events.contains(.streak(1)))
        #expect(yumi.craving != nil)
    }

    @Test func feedingDiscoversHisTasteOnce() {
        var yumi = fresh()
        var random = SeededGenerator(seed: 1)
        yumi.needs.hunger = 30
        let first = yumi.feed(fraise, now: at(1, 9), catalog: catalog, random: &random)
        #expect(first.contains(.discovered(food: "fraise", taste: .loves)))
        #expect(first.contains(.xp(Rewards.lovedFoodXP)))
        #expect(yumi.needs.hunger == 45)
        #expect(yumi.inventory.foods["fraise"] == 2)
        let second = yumi.feed(fraise, now: at(1, 9), catalog: catalog, random: &random)
        #expect(!second.contains { if case .discovered = $0 { true } else { false } })
        #expect(yumi.evolution.points.gourmand == 4)
    }

    @Test func heEatsBroccoliPullingAFace() {
        var yumi = fresh()
        var random = SeededGenerator(seed: 1)
        yumi.needs.hunger = 30
        yumi.needs.mood = 50
        _ = yumi.feed(brocoli, now: at(1, 9), catalog: catalog, random: &random)
        #expect(yumi.needs.hunger == 40)
        #expect(yumi.needs.mood == 42)
        let result1 = yumi.feed(brocoli, now: at(1, 9), catalog: catalog, random: &random)
        #expect(result1 == [.refused(.outOfStock)])
    }

    @Test func aFulfilledCravingBringsItsBonusThenAnotherLater() {
        var yumi = fresh()
        var random = SeededGenerator(seed: 1)
        yumi.craving = .flavor(.fruit)
        let events = yumi.feed(fraise, now: at(1, 9), catalog: catalog, random: &random)
        #expect(events.contains(.cravingMet(.flavor(.fruit))))
        #expect(events.contains(.xp(Rewards.cravingXP)))
        #expect(yumi.craving == nil)
        let wait = yumi.nextCravingAt!.timeIntervalSince(at(1, 9))
        #expect(wait >= 20 * 60 && wait <= 60 * 60)
        // Not yet, then yes
        let result2 = yumi.advance(to: at(1, 9, 10), calendar: paris, random: &random)
        #expect(result2.allSatisfy { if case .newCraving = $0 { false } else { true } })
        _ = yumi.advance(to: at(1, 10, 5), calendar: paris, random: &random)
        #expect(yumi.craving != nil)
    }

    @Test func lockedThingsWaitForTheirLevel() {
        var yumi = fresh()
        var random = SeededGenerator(seed: 1)
        let result3 = yumi.hug(catalog.hugs[1], now: at(1, 9), catalog: catalog, random: &random)
        #expect(result3 == [.refused(.locked(level: 18))])
        let result4 = yumi.played(catalog.games[1], score: 50, now: at(1, 9), catalog: catalog, random: &random)
        #expect(result4 == [.refused(.locked(level: 12))])
        let result5 = yumi.buy(item: couronne)
        #expect(result5 == [.refused(.locked(level: 30))])
    }

    @Test func asleepHeDoesNothingAndWakesUpRested() {
        var yumi = fresh()
        var random = SeededGenerator(seed: 1)
        yumi.needs.sleep = 40
        _ = yumi.goToSleep()
        let result6 = yumi.hug(catalog.hugs[0], now: at(1, 22), catalog: catalog, random: &random)
        #expect(result6 == [.refused(.asleep)])
        let events = yumi.advance(to: at(2, 4), calendar: paris, random: &random)
        #expect(events.contains(.wokeUp))
        #expect(!yumi.asleep)
    }

    @Test func aGameGivesXPAndCoinsWithTheScore() {
        var yumi = fresh()
        var random = SeededGenerator(seed: 1)
        let events = yumi.played(catalog.games[0], score: 80, now: at(1, 9), catalog: catalog, random: &random)
        #expect(events.contains(.coins(16)))
        #expect(events.contains(.xp(22)))
        #expect(yumi.inventory.coins == 116)
        #expect(yumi.evolution.points.sportif == 2)
    }

    @Test func levelsGiveTheirRewards() {
        var yumi = fresh()
        var random = SeededGenerator(seed: 1)
        yumi.progress.xp = 105
        // Read an anecdote: +40 XP crosses level 2 (50 coins)
        let events = yumi.read(pieuvre, now: at(1, 9), calendar: paris, catalog: catalog)
        #expect(events.contains(.levelUp(2)))
        #expect(events.contains(.reward(catalog.rewards[0])))
        #expect(yumi.inventory.coins == 100 + Rewards.anecdoteCoins + 50)
        // Then a lot at once: the bonnet of level 3 and two cakes of level 4
        yumi.progress.xp = 0
        _ = yumi.played(catalog.games[0], score: 0, now: at(1, 9), catalog: catalog, random: &random)
        yumi.progress.xp = Progress.xpNeeded(forLevel: 2) - 1
        _ = yumi.hug(catalog.hugs[0], now: at(1, 9), catalog: catalog, random: &random)
        #expect(yumi.progress.level == 3)
        #expect(yumi.inventory.items.contains("bonnet"))
    }

    @Test func shoppingAndDressing() {
        var yumi = fresh()
        let result7 = yumi.wear(bonnet)
        #expect(result7 == [.refused(.notOwned)])
        let result8 = yumi.buy(item: bonnet)
        #expect(result8 == [.coins(-60)])
        let result9 = yumi.buy(item: bonnet)
        #expect(result9 == [.refused(.alreadyDone)])
        let result10 = yumi.buy(food: gateau)
        #expect(result10 == [.coins(-20)])
        let result11 = yumi.buy(food: gateau)
        #expect(result11 == [.coins(-20)])
        let result12 = yumi.buy(food: gateau)
        #expect(result12 == [.refused(.notEnoughCoins)])
        let result13 = yumi.wear(bonnet)
        #expect(result13 == [])
        #expect(yumi.inventory.worn(.head) == "bonnet")
        yumi.takeOff(.head)
        #expect(yumi.inventory.worn(.head) == nil)
    }
}

@Suite struct CompanionAnecdoteTests {
    @Test func theAnecdoteStaysAllDayAndChangesTheNext() {
        var yumi = fresh()
        let result14 = yumi.anecdoteOfTheDay(now: at(1, 8), calendar: paris, catalog: catalog)
        #expect(result14?.id == "pieuvre")
        _ = yumi.read(pieuvre, now: at(1, 8), calendar: paris, catalog: catalog)
        // Same day: still the octopus, already read
        let result15 = yumi.anecdoteOfTheDay(now: at(1, 22), calendar: paris, catalog: catalog)
        #expect(result15?.id == "pieuvre")
        let result16 = yumi.read(pieuvre, now: at(1, 22), calendar: paris, catalog: catalog)
        #expect(result16 == [.refused(.alreadyDone)])
        let result17 = yumi.anecdoteOfTheDay(now: at(2, 8), calendar: paris, catalog: catalog)
        #expect(result17?.id == "lune")
    }

    @Test func theQuizComesTheNextDay() {
        var yumi = fresh()
        _ = yumi.read(pieuvre, now: at(1, 8), calendar: paris, catalog: catalog)
        #expect(yumi.pendingQuiz(now: at(1, 20), calendar: paris, catalog: catalog) == nil)
        #expect(yumi.pendingQuiz(now: at(2, 8), calendar: paris, catalog: catalog)?.id == "pieuvre")
        let events = yumi.answerQuiz(1, now: at(2, 8), calendar: paris, catalog: catalog)
        #expect(events.contains(.xp(Rewards.quizXP)))
        #expect(yumi.quizzesPassed == 1)
        #expect(yumi.pendingQuiz(now: at(2, 9), calendar: paris, catalog: catalog) == nil)
    }

    @Test func aWrongAnswerEndsTheQuizWithoutReward() {
        var yumi = fresh()
        _ = yumi.read(pieuvre, now: at(1, 8), calendar: paris, catalog: catalog)
        let result18 = yumi.answerQuiz(0, now: at(2, 8), calendar: paris, catalog: catalog)
        #expect(result18 == [])
        #expect(yumi.quizzesPassed == 0)
        let result19 = yumi.answerQuiz(1, now: at(2, 8), calendar: paris, catalog: catalog)
        #expect(result19 == [.refused(.unknown)])
    }
}

@Suite struct CompanionCatalogTests {
    @Test func theTestCatalogIsClean() {
        #expect(catalog.problems() == [])
    }

    @Test func mistakesInTheContentAreCaught() {
        var broken = catalog
        broken.foods.append(fraise)
        broken.hugs[0].name.en = " "
        broken.anecdotes[0].quiz.correct = 5
        broken.rewards.append(Reward(level: 5, kind: .item, id: "chapeau-fantome"))
        broken.starter.foods["pizza"] = 1
        let problems = broken.problems()
        #expect(problems.contains("food fraise appears twice"))
        #expect(problems.contains("hug chatouilles: no English"))
        #expect(problems.contains("anecdote pieuvre: no right answer"))
        #expect(problems.contains("reward of level 5: unknown item chapeau-fantome"))
        #expect(problems.contains("starter: unknown food pizza"))
    }

    @Test func textsFollowTheLanguage() {
        #expect(fraise.name.text(for: "fr-FR") == "Fraise")
        #expect(fraise.name.text(for: "en") == "Strawberry")
        #expect(fraise.name.text(for: "de") == "Strawberry")
    }

    @Test func theCatalogReadsFromJSON() throws {
        let json = """
        {"foods":[{"id":"pomme","name":{"fr":"Pomme","en":"Apple"},"emoji":"🍎","flavor":"fruit","taste":"likes","feeds":12,"price":6}],
         "wardrobe":[],"hugs":[],"games":[],"anecdotes":[],
         "rewards":[{"level":2,"kind":"food","id":"pomme","amount":3}],
         "starter":{"coins":50,"foods":{"pomme":2},"items":[]}}
        """
        let read = try Catalog.load(from: Data(json.utf8))
        #expect(read.foods.first?.level == 1)
        #expect(read.rewards.first?.amount == 3)
        #expect(read.problems() == [])
    }
}

@Suite struct CompanionStoreTests {
    private func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("yumi-companion-\(UUID().uuidString)")
    }

    @Test func heIsSavedAndReadBack() throws {
        let store = CompanionStore(url: folder().appendingPathComponent("yumi.json"))
        #expect(try store.load() == nil)
        var yumi = fresh()
        var random = SeededGenerator(seed: 3)
        _ = yumi.advance(to: at(1, 12), calendar: paris, random: &random)
        _ = yumi.feed(fraise, now: at(1, 12), catalog: catalog, random: &random)
        _ = yumi.goToSleep()
        try store.save(yumi)
        #expect(try store.load() == yumi)
    }

    @Test func anUnreadableFileIsSetAsideNotLost() throws {
        let dir = folder()
        let url = dir.appendingPathComponent("yumi.json")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("pas du json".utf8).write(to: url)
        let store = CompanionStore(url: url)
        let yumi = store.loadOrStart(now: at(1, 9), catalog: catalog)
        #expect(yumi.inventory.coins == 100)
        let kept = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        #expect(kept.contains { $0.hasPrefix("yumi.unreadable-") })
    }

    @Test func aNewerFileIsNotOverwritten() throws {
        let dir = folder()
        let url = dir.appendingPathComponent("yumi.json")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(#"{"version": 99}"#.utf8).write(to: url)
        #expect(throws: CompanionStore.LoadError.newerVersion(99)) { try CompanionStore(url: url).load() }
        _ = CompanionStore(url: url).loadOrStart(now: at(1, 9), catalog: catalog)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func aClockGoneBackChangesNothing() {
        var yumi = fresh(at(1, 12))
        var random = SeededGenerator(seed: 1)
        let before = yumi.needs
        _ = yumi.advance(to: at(1, 8), calendar: paris, random: &random)
        #expect(yumi.needs == before)
        #expect(yumi.lastUpdate == at(1, 12))
    }
}

// MARK: - Kitchen (step 6)

private let lait = Food(id: "lait", name: text("Lait", "Milk"), emoji: "🥛", flavor: .drink, taste: .likes, feeds: 8, price: 3)
private let smoothie = Food(id: "smoothie", name: text("Smoothie", "Smoothie"), emoji: "🥤", flavor: .drink, taste: .loves,
                            feeds: 20, price: 15, sold: false)
private let fraisier = Food(id: "fraisier", name: text("Fraisier", "Strawberry cake"), emoji: "🎂", flavor: .sweet, taste: .loves,
                            feeds: 40, price: 40, sold: false)
private let echarpe = WardrobeItem(id: "echarpe", name: text("Écharpe", "Scarf"), slot: .neck, look: "scarf", rarity: .common, price: 80)
private let menthe = WardrobeItem(id: "contour-menthe", name: text("Contour menthe", "Mint rim"), slot: .rim,
                                  look: "3FFFC2-1FD1A0-B8FFE8", rarity: .rare, price: 150)

private let kitchen: Catalog = {
    var kitchen = catalog
    kitchen.foods += [lait, smoothie, fraisier]
    kitchen.wardrobe += [echarpe, menthe]
    kitchen.recipes = [Recipe(id: "smoothie", ingredients: ["fraise", "lait"], result: "smoothie"),
                       Recipe(id: "fraisier", ingredients: ["fraise", "fraise", "gateau"], result: "fraisier")]
    return kitchen
}()

/// A new Yumi (3 strawberries, 1 broccoli) with a milk and a cake more.
private func cook() -> Companion {
    var yumi = Companion(now: at(1, 9), catalog: kitchen)
    yumi.inventory.foods["lait"] = 1
    yumi.inventory.foods["gateau"] = 1
    return yumi
}

@Suite struct CompanionKitchenTests {
    @Test func theKitchenCatalogIsClean() {
        #expect(kitchen.problems() == [])
    }

    @Test func aRecipeMatchesWhateverTheOrderButNotTheCount() {
        #expect(kitchen.recipe(for: ["lait", "fraise"])?.id == "smoothie")
        #expect(kitchen.recipe(for: ["fraise", "lait"])?.id == "smoothie")
        #expect(kitchen.recipe(for: ["fraise", "gateau", "fraise"])?.id == "fraisier")
        #expect(kitchen.recipe(for: ["fraise", "gateau"]) == nil)
        #expect(kitchen.recipe(for: ["fraise", "lait", "lait"]) == nil)
    }

    @Test func aRecipeFoundTheFirstTimeJoinsTheBook() {
        var yumi = cook()
        var random = SeededGenerator(seed: 1)
        let events = yumi.cook(["lait", "fraise"], now: at(1, 10), catalog: kitchen, random: &random)
        #expect(events == [.recipeFound("smoothie"), .xp(20)])
        #expect(Rewards.recipeXP == 20)
        #expect(yumi.recipes == ["smoothie"])
        #expect(yumi.inventory.foods["fraise"] == 2)
        #expect(yumi.inventory.foods["lait"] == 0)
        #expect(yumi.inventory.foods["smoothie"] == 1)
        #expect(yumi.progress.xp == 20)
        #expect(yumi.evolution.points.gourmand == 3)
    }

    @Test func aKnownRecipeOnlyMakesTheDish() {
        var yumi = cook()
        var random = SeededGenerator(seed: 1)
        _ = yumi.cook(["fraise", "lait"], now: at(1, 10), catalog: kitchen, random: &random)
        yumi.inventory.foods["lait"] = 1
        let events = yumi.cook(["fraise", "lait"], now: at(1, 11), catalog: kitchen, random: &random)
        #expect(events == [.cooked("smoothie")])
        #expect(yumi.inventory.foods["smoothie"] == 2)
        #expect(yumi.inventory.foods["fraise"] == 1)
        #expect(yumi.recipes == ["smoothie"])
        #expect(yumi.progress.xp == 20)
        #expect(yumi.evolution.points.gourmand == 3)
    }

    @Test func aDishCanBeNeededTwice() {
        var yumi = cook()
        var random = SeededGenerator(seed: 1)
        let events = yumi.cook(["fraise", "gateau", "fraise"], now: at(1, 10), catalog: kitchen, random: &random)
        #expect(events == [.recipeFound("fraisier"), .xp(20)])
        #expect(yumi.inventory.foods["fraise"] == 1)
        #expect(yumi.inventory.foods["gateau"] == 0)
        #expect(yumi.inventory.foods["fraisier"] == 1)
    }

    @Test func missingPortionsUseNothing() {
        var yumi = cook()
        var random = SeededGenerator(seed: 1)
        // One broccoli only, two needed
        #expect(yumi.cook(["brocoli", "brocoli"], now: at(1, 10), catalog: kitchen, random: &random) == [.refused(.outOfStock)])
        #expect(yumi.cook(["fraise", "pizza"], now: at(1, 10), catalog: kitchen, random: &random) == [.refused(.outOfStock)])
        #expect(yumi.inventory.foods["brocoli"] == 1)
        #expect(yumi.inventory.foods["fraise"] == 3)
    }

    @Test func aFailedDishLosesTheIngredients() {
        var yumi = cook()
        var random = SeededGenerator(seed: 1)
        #expect(yumi.cook(["fraise", "brocoli"], now: at(1, 10), catalog: kitchen, random: &random) == [.cookingFailed])
        #expect(yumi.inventory.foods["fraise"] == 2)
        #expect(yumi.inventory.foods["brocoli"] == 0)
        #expect(yumi.recipes == [])
        #expect(yumi.progress.xp == 0)
    }

    @Test func thePotTakesTwoOrThreeIngredientsAndAnAwakeCook() {
        var yumi = cook()
        var random = SeededGenerator(seed: 1)
        #expect(yumi.cook(["fraise"], now: at(1, 10), catalog: kitchen, random: &random) == [.refused(.unknown)])
        #expect(yumi.cook(["fraise", "fraise", "lait", "gateau"], now: at(1, 10), catalog: kitchen, random: &random) == [.refused(.unknown)])
        _ = yumi.goToSleep()
        #expect(yumi.cook(["fraise", "lait"], now: at(1, 10), catalog: kitchen, random: &random) == [.refused(.asleep)])
        #expect(yumi.inventory.foods["fraise"] == 3)
        #expect(yumi.inventory.foods["lait"] == 1)
    }

    @Test func aDishOfTheKitchenIsNotSold() {
        var yumi = cook()
        #expect(yumi.buy(food: smoothie) == [.refused(.unknown)])
        #expect(yumi.inventory.coins == 100)
        #expect(yumi.buy(food: lait) == [.coins(-3)])
    }

    @Test func kitchenAndLookMistakesAreCaught() {
        var broken = kitchen
        broken.recipes += [Recipe(id: "seul", ingredients: ["fraise"], result: "smoothie"),
                           Recipe(id: "mystere", ingredients: ["fraise", "licorne"], result: "lait"),
                           Recipe(id: "fantome", ingredients: ["lait", "brocoli"], result: "fantome"),
                           Recipe(id: "double", ingredients: ["lait", "fraise"], result: "fraisier")]
        broken.wardrobe += [WardrobeItem(id: "vide", name: text("Vide", "Empty"), slot: .head, look: "", rarity: .common, price: 1),
                            WardrobeItem(id: "gris", name: text("Gris", "Grey"), slot: .rim, look: "AAAAAA-BBBBBB", rarity: .common, price: 1),
                            WardrobeItem(id: "vert", name: text("Vert", "Green"), slot: .rim, look: "00FF00-00FF0G-00AA00",
                                         rarity: .common, price: 1)]
        let problems = broken.problems()
        #expect(problems.contains("recipe seul: needs 2 or 3 ingredients"))
        #expect(problems.contains("recipe mystere: unknown ingredient licorne"))
        #expect(problems.contains("recipe mystere: lait is sold, it should only be cooked"))
        #expect(problems.contains("recipe fantome: unknown result fantome"))
        #expect(problems.contains("recipe double: same ingredients as another recipe"))
        #expect(problems.contains("item vide: look  is not a name"))
        #expect(problems.contains("item gris: look AAAAAA-BBBBBB is not three hex colours"))
        #expect(problems.contains("item vert: look 00FF00-00FF0G-00AA00 is not three hex colours"))
        #expect(problems.count == 8)
    }

    @Test func rimColoursAreRead() {
        #expect(Catalog.rimColors("3FE0FF-7B5CFF-FF4DD2") == [0x3FE0FF, 0x7B5CFF, 0xFF4DD2])
        #expect(Catalog.rimColors("3FE0FF") == nil)
    }

    @Test func theKitchenReadsFromJSONWithItsDefaults() throws {
        let json = """
        {"foods":[{"id":"pomme","name":{"fr":"Pomme","en":"Apple"},"emoji":"🍎","flavor":"fruit","taste":"likes","feeds":12,"price":6},
                  {"id":"compote","name":{"fr":"Compote","en":"Apple sauce"},"emoji":"🥣","flavor":"sweet","taste":"loves",
                   "feeds":20,"price":12,"sold":false}],
         "wardrobe":[{"id":"bonnet","name":{"fr":"Bonnet","en":"Beanie"},"slot":"head","look":"beanie","rarity":"common","price":10}],
         "hugs":[],"games":[],"anecdotes":[],"rewards":[],
         "starter":{"coins":50,"foods":{},"items":[]},
         "recipes":[{"id":"compote","ingredients":["pomme","pomme"],"result":"compote"}]}
        """
        let read = try Catalog.load(from: Data(json.utf8))
        #expect(read.food("pomme")?.sold == true)
        #expect(read.food("compote")?.sold == false)
        #expect(read.item("bonnet")?.look == "beanie")
        #expect(read.recipe(for: ["pomme", "pomme"])?.result == "compote")
        #expect(read.problems() == [])

        let withoutRecipes = """
        {"foods":[],"wardrobe":[],"hugs":[],"games":[],"anecdotes":[],"rewards":[],"starter":{"coins":0,"foods":{},"items":[]}}
        """
        #expect(try Catalog.load(from: Data(withoutRecipes.utf8)).recipes == [])
    }

    @Test func aYumiSavedBeforeTheKitchenStillOpens() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("yumi-companion-\(UUID().uuidString)")
        let url = dir.appendingPathComponent("yumi.json")
        let store = CompanionStore(url: url)
        var yumi = cook()
        var random = SeededGenerator(seed: 1)
        _ = yumi.cook(["fraise", "lait"], now: at(1, 10), catalog: kitchen, random: &random)
        try store.save(yumi)
        #expect(try store.load()?.recipes == ["smoothie"])

        // The file as the step 5 app wrote it: no recipes key
        var object = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        #expect(object.removeValue(forKey: "recipes") != nil)
        try JSONSerialization.data(withJSONObject: object).write(to: url)
        let old = try #require(try store.load())
        #expect(old.recipes == [])
        #expect(old.inventory.foods["smoothie"] == 1)
        #expect(old.lastUpdate == yumi.lastUpdate)
    }
}

@Suite struct CompanionCareTests {
    @Test func everyCareHelpsAndGivesXP() {
        for care in Care.allCases {
            var yumi = fresh()
            var random = SeededGenerator(seed: 2)
            yumi.needs = Needs(hunger: 50, sleep: 50, hygiene: 40, mood: 50, health: 50)
            let before = yumi.needs
            let events = yumi.care(care, now: at(1, 9), catalog: catalog, random: &random)
            #expect(events.contains(.xp(Rewards.careXP)), "\(care)")
            #expect(yumi.needs.hygiene + yumi.needs.health > before.hygiene + before.health, "\(care)")
        }
    }
}

