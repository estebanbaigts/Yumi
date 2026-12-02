import SwiftUI

/// The Placard tab: his provisions by aisle, and the kitchen where two or three dishes make a new
/// one (screen 6 of `design/refonte-ile/compagnon/06-placard.html`).
struct PhonePlacardView: View {
    let phone: Phone
    @State private var kitchen = false
    @State private var aisle: PhoneAisle = .fruit

    private var game: PhoneCompanion { phone.companion }
    private var state: Companion { game.state }

    var body: some View {
        ZStack(alignment: .top) {
            PhoneTheme.background
            ScrollView {
                VStack(alignment: .leading, spacing: u(12)) {
                    header
                    PhonePlacardTop(phone: phone)
                    Picker("", selection: $kitchen) {
                        Text(loc("🧺 Provisions")).tag(false)
                        Text(loc("🍳 Cuisine")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    if kitchen {
                        PhoneKitchen(game: game)
                    } else {
                        PhoneAisleChips(game: game, aisle: $aisle)
                        PhoneAisleGrid(game: game, aisle: aisle)
                        Text(loc("❤️ adore · 🙂 aime · 😖 déteste · ❓ jamais goûté"))
                            .font(.system(size: u(10))).foregroundStyle(PhoneTheme.soft)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, u(14))
                .padding(.bottom, u(20))
            }
            .scrollIndicators(.hidden)
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: u(16))
                    Color.black
                }
            }
            if let toast = game.toast {
                PhoneToastView(toast: toast).id(toast.id)
            }
        }
    }

    private var header: some View {
        HStack {
            Text(loc("Placard")).font(.system(size: u(24), weight: .bold))
            Spacer()
            PhonePill(text: "🪙 \(state.inventory.coins)", label: loc("\(state.inventory.coins) pièces"))
        }
        .padding(.top, u(2))
    }
}

/// His little self at the top of the Placard: what he says, what he wants, his belly.
private struct PhonePlacardTop: View {
    let phone: Phone

    private var game: PhoneCompanion { phone.companion }
    private var state: Companion { game.state }

    var body: some View {
        VStack(alignment: .leading, spacing: u(8)) {
            HStack(spacing: u(10)) {
                PhoneMiniYumi(state: state.asleep ? .sleeping : .idle, growth: PhoneCompanion.growth(state.evolution.stage),
                              outfit: game.outfit, mirror: phone.character)
                    .frame(width: u(78), height: u(78))
                VStack(alignment: .leading, spacing: u(5)) {
                    Text(loc("\(state.tastes.count) / \(game.catalog.foods.count) plats goûtés")).phoneEyebrow(PhoneTheme.soft)
                    if !phone.character.remark.isEmpty {
                        Text(phone.character.remark)
                            .font(.system(size: u(12), weight: .medium))
                            .fixedSize(horizontal: false, vertical: true)
                            .id(phone.character.remarkID)
                            .transition(.opacity)
                    }
                    HStack(spacing: u(6)) {
                        Text(loc("Ventre")).font(.system(size: u(10), weight: .semibold)).foregroundStyle(PhoneTheme.soft)
                        PhoneBar(value: state.needs.hunger / 100, color: PhoneTheme.amber)
                        Text("\(Int(state.needs.hunger)) %").font(.system(size: u(10), weight: .semibold)).monospacedDigit()
                            .foregroundStyle(PhoneTheme.soft)
                    }
                }
            }
            if let craving = game.cravingLine {
                Label(craving, systemImage: "sparkles")
                    .font(.system(size: u(12), weight: .semibold)).foregroundStyle(PhoneTheme.amber)
                    .padding(.horizontal, u(10)).padding(.vertical, u(6))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(PhoneTheme.amber.opacity(0.12), in: RoundedRectangle(cornerRadius: u(12), style: .continuous))
            }
        }
        .phoneTile()
        .animation(.easeOut(duration: 0.25), value: phone.character.remarkID)
    }
}

// MARK: - Aisles

/// The aisles of the cupboard: one per kind of dish, and the dishes only cooking gives.
enum PhoneAisle: Hashable, CaseIterable {
    case fruit, sweet, savory, world, drink, weird, recipes

    var flavor: Flavor? {
        switch self {
        case .fruit: .fruit
        case .sweet: .sweet
        case .savory: .savory
        case .world: .world
        case .drink: .drink
        case .weird: .weird
        case .recipes: nil
        }
    }

    var emoji: String {
        switch self {
        case .fruit: "🍓"
        case .sweet: "🍬"
        case .savory: "🥨"
        case .world: "🌍"
        case .drink: "🧃"
        case .weird: "🦑"
        case .recipes: "🍳"
        }
    }

    var title: String {
        switch self {
        case .fruit: loc("Fruits")
        case .sweet: loc("Sucré")
        case .savory: loc("Salé")
        case .world: loc("Plats du monde")
        case .drink: loc("Boissons")
        case .weird: loc("Bizarre")
        case .recipes: loc("Recettes")
        }
    }

    /// Its dishes: those sold, of its kind; for the recipes, those only cooking gives.
    func foods(in catalog: Catalog) -> [Food] {
        let foods = if let flavor { catalog.foods.filter { $0.sold && $0.flavor == flavor } } else { catalog.foods.filter { !$0.sold } }
        return foods.sorted { ($0.level, $0.price) < ($1.level, $1.price) }
    }
}

private struct PhoneAisleChips: View {
    let game: PhoneCompanion
    @Binding var aisle: PhoneAisle

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: u(6)) {
                ForEach(PhoneAisle.allCases, id: \.self) { item in
                    let foods = item.foods(in: game.catalog)
                    let tasted = foods.filter { game.state.tastes[$0.id] != nil }.count
                    Button { aisle = item } label: {
                        HStack(spacing: u(4)) {
                            Text(item.emoji)
                            Text(item.title).font(.system(size: u(12), weight: .semibold))
                            Text("\(tasted)/\(foods.count)").font(.system(size: u(10), weight: .medium)).monospacedDigit()
                                .foregroundStyle(aisle == item ? .white.opacity(0.8) : PhoneTheme.dim)
                        }
                        .padding(.horizontal, u(10)).frame(height: u(30))
                        .background(aisle == item ? AnyShapeStyle(PhoneTheme.violet) : AnyShapeStyle(.white.opacity(0.08)), in: Capsule())
                    }
                    .buttonStyle(PhonePressStyle())
                    .accessibilityAddTraits(aisle == item ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }
}

private struct PhoneAisleGrid: View {
    let game: PhoneCompanion
    let aisle: PhoneAisle

    private var state: Companion { game.state }
    private let columns = [GridItem(.adaptive(minimum: u(86)), spacing: u(8))]

    var body: some View {
        let foods = aisle.foods(in: game.catalog)
        if foods.isEmpty {
            Text(aisle == .recipes ? loc("Aucune recette à inventer pour l'instant.") : loc("Ce rayon est vide pour l'instant."))
                .font(.callout).foregroundStyle(PhoneTheme.soft).frame(maxWidth: .infinity).padding(.vertical, u(20))
        } else {
            LazyVGrid(columns: columns, spacing: u(8)) {
                ForEach(foods) { food in tile(food) }
            }
        }
    }

    @ViewBuilder private func tile(_ food: Food) -> some View {
        let owned = state.inventory.foods[food.id] ?? 0
        let locked = food.sold && food.level > state.progress.level
        // A dish of the kitchen stays a mystery until it is cooked once
        let secret = !food.sold && owned == 0 && state.tastes[food.id] == nil && game.foundRecipe(making: food) == nil
        VStack(spacing: u(4)) {
            Button {
                if owned > 0 { game.feed(food) } else if food.sold, !locked { game.buy(food) }
            } label: {
                VStack(spacing: u(3)) {
                    Text(secret ? "❔" : food.emoji).font(.system(size: u(26)))
                    Text(secret ? "???" : game.text(food.name))
                        .font(.system(size: u(11), weight: .semibold)).lineLimit(2).multilineTextAlignment(.center)
                        .minimumScaleFactor(0.85)
                    Text(owned > 0 ? "× \(owned)" : loc("Plus rien"))
                        .font(.system(size: u(10), weight: .medium)).monospacedDigit()
                        .foregroundStyle(owned > 0 ? PhoneTheme.soft : PhoneTheme.dim)
                }
                .frame(maxWidth: .infinity).padding(.top, u(8))
            }
            .buttonStyle(PhonePressStyle())
            .disabled(owned == 0 && (!food.sold || locked))
            buyLine(food, locked: locked, secret: secret)
        }
        .padding(.horizontal, u(4)).padding(.bottom, u(6))
        .frame(minHeight: u(118), alignment: .top)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: u(14), style: .continuous))
        .overlay {
            if !locked, state.craving == .flavor(food.flavor), !state.asleep {
                RoundedRectangle(cornerRadius: u(14), style: .continuous).strokeBorder(PhoneTheme.amber, lineWidth: 1.5)
            }
        }
        .overlay(alignment: .topTrailing) {
            if !secret { Text(mark(food)).font(.system(size: u(11))).padding(u(5)) }
        }
        .opacity(locked ? 0.45 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(secret ? loc("Recette secrète") : "\(game.text(food.name)), \(owned)"))
    }

    @ViewBuilder private func buyLine(_ food: Food, locked: Bool, secret: Bool) -> some View {
        let style = Font.system(size: u(10), weight: .bold)
        if !food.sold {
            Text(secret ? loc("À inventer") : loc("Cuisine")).font(style).foregroundStyle(PhoneTheme.amber)
                .frame(height: u(22))
        } else if locked {
            Text(loc("Niv. \(food.level)")).font(style).foregroundStyle(PhoneTheme.soft).frame(height: u(22))
        } else {
            Button { game.buy(food) } label: {
                Text("+ 🪙 \(food.price)").font(style).monospacedDigit()
                    .padding(.horizontal, u(8)).frame(height: u(22))
                    .background(.white.opacity(0.1), in: Capsule())
            }
            .buttonStyle(PhonePressStyle())
            .accessibilityLabel(Text(loc("Acheter pour \(food.price) pièces")))
        }
    }

    private func mark(_ food: Food) -> String {
        switch state.tastes[food.id] {
        case .loves: "❤️"
        case .likes: "🙂"
        case .dislikes: "😖"
        case nil: "❓"
        }
    }
}

// MARK: - Kitchen

/// The pot: two or three dishes, « Cuisiner », what came out, and the book of the recipes.
private struct PhoneKitchen: View {
    let game: PhoneCompanion
    @State private var pot: [Food] = []
    @State private var result: PhoneCooked?

    private var state: Companion { game.state }
    private let columns = [GridItem(.adaptive(minimum: u(64)), spacing: u(6))]

    /// The dishes owned, minus what is in the pot already.
    private var left: [(food: Food, count: Int)] {
        game.catalog.foods.compactMap { food in
            let count = (state.inventory.foods[food.id] ?? 0) - pot.filter { $0.id == food.id }.count
            return (state.inventory.foods[food.id] ?? 0) > 0 ? (food, count) : nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: u(12)) {
            potCard
            // It stays until the next dish, or a tap on it: the ingredients below never move
            // while one is picking them
            if let result {
                PhoneCookedCard(game: game, result: result).id(resultKey(result))
                    .onTapGesture { self.result = nil }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(Text(loc("Touche pour fermer")))
            }
            Text(loc("Ingrédients · touche pour ajouter")).phoneEyebrow(PhoneTheme.soft)
            ingredients
            PhoneRecipeBook(game: game, pot: pot) { ingredients in
                pot = ingredients
                result = nil
            }
        }
        .animation(.spring(duration: 0.35), value: result)
        .animation(.spring(duration: 0.25), value: pot)
    }

    private var potCard: some View {
        VStack(alignment: .leading, spacing: u(10)) {
            HStack {
                VStack(alignment: .leading, spacing: u(1)) {
                    Text(loc("La marmite")).font(.system(size: u(15), weight: .bold))
                    Text(loc("Choisis 2 ou 3 ingrédients, puis cuisine")).font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft)
                }
                Spacer()
                Text("🍲").font(.system(size: u(28)))
            }
            HStack(spacing: u(8)) {
                ForEach(0..<3, id: \.self) { index in
                    Button {
                        if pot.indices.contains(index) { pot.remove(at: index) }
                    } label: {
                        Text(pot.indices.contains(index) ? pot[index].emoji : "+")
                            .font(.system(size: u(pot.indices.contains(index) ? 28 : 18), weight: .semibold))
                            .foregroundStyle(PhoneTheme.dim)
                            .frame(maxWidth: .infinity).frame(height: u(58))
                            .background(.white.opacity(pot.indices.contains(index) ? 0.1 : 0.04),
                                        in: RoundedRectangle(cornerRadius: u(14), style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: u(14), style: .continuous)
                                .strokeBorder(.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: pot.indices.contains(index) ? [] : [4])))
                    }
                    .buttonStyle(PhonePressStyle())
                    .disabled(!pot.indices.contains(index))
                    .accessibilityLabel(Text(pot.indices.contains(index) ? game.text(pot[index].name) : loc("Place libre")))
                }
            }
            if let hint {
                Label(hint.text, systemImage: hint.symbol)
                    .font(.system(size: u(12), weight: .semibold))
                    .foregroundStyle(hint.color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            }
            HStack(spacing: u(8)) {
                Button { pot = [] } label: {
                    Text(loc("Vider")).font(.system(size: u(13), weight: .semibold))
                        .frame(maxWidth: .infinity).frame(height: u(38))
                        .background(.white.opacity(0.08), in: Capsule())
                }
                .buttonStyle(PhonePressStyle())
                .disabled(pot.isEmpty)
                Button {
                    result = game.cook(pot)
                    pot = []
                } label: {
                    Text(state.asleep ? loc("Il dort…") : loc("Cuisiner"))
                        .font(.system(size: u(13), weight: .bold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity).frame(height: u(38))
                        .background(PhoneTheme.amber, in: Capsule())
                }
                .buttonStyle(PhonePressStyle())
                .disabled(pot.count < 2 || state.asleep)
                .opacity(pot.count < 2 || state.asleep ? 0.45 : 1)
                .layoutPriority(1)
            }
        }
        .phoneTile(PhoneTheme.amber)
    }

    @ViewBuilder private var ingredients: some View {
        if left.isEmpty {
            Text(loc("Le placard est vide. Passe aux provisions !"))
                .font(.callout).foregroundStyle(PhoneTheme.soft).frame(maxWidth: .infinity).padding(.vertical, u(12))
        } else {
            LazyVGrid(columns: columns, spacing: u(6)) {
                ForEach(left, id: \.food.id) { item in
                    Button {
                        guard pot.count < 3, item.count > 0 else { return }
                        pot.append(item.food)
                    } label: {
                        VStack(spacing: u(2)) {
                            Text(item.food.emoji).font(.system(size: u(22)))
                            Text("× \(item.count)").font(.system(size: u(10), weight: .medium)).monospacedDigit()
                                .foregroundStyle(PhoneTheme.soft)
                        }
                        .frame(maxWidth: .infinity).frame(height: u(56))
                        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: u(12), style: .continuous))
                    }
                    .buttonStyle(PhonePressStyle())
                    .disabled(pot.count >= 3 || item.count == 0)
                    .opacity(item.count == 0 ? 0.4 : 1)
                    .accessibilityLabel(Text("\(game.text(item.food.name)), \(item.count)"))
                }
            }
        }
    }

    /// A clue while the pot fills: a recipe already known, a promising mix, or a dead end.
    private var hint: (text: String, symbol: String, color: Color)? {
        guard !pot.isEmpty else { return nil }
        let ids = pot.map(\.id)
        if pot.count >= 2, let recipe = game.catalog.recipe(for: ids) {
            if state.recipes.contains(recipe.id), let dish = game.catalog.food(recipe.result) {
                return (loc("Tu connais cette recette : \(dish.emoji) \(game.text(dish.name)) !"), "checkmark.seal.fill", PhoneTheme.mint)
            }
            return (loc("Ça sent très bon… Une nouvelle recette ? Essaie !"), "sparkles", PhoneTheme.amber)
        }
        let missing = game.catalog.recipes.compactMap { PhoneKitchenClue.missing(ids, in: $0) }.min()
        if let missing, missing > 0, pot.count < 3 {
            return (missing == 1 ? loc("Bonne piste ! Il manque encore un ingrédient.")
                                 : loc("Bonne piste ! Il manque encore \(missing) ingrédients."), "flame.fill", PhoneTheme.amber)
        }
        if pot.count == 1 { return (loc("Ajoute un deuxième ingrédient."), "plus.circle", PhoneTheme.soft) }
        return (loc("Hmm… ça risque de rater. Regarde les indices du carnet."), "exclamationmark.triangle", PhoneTheme.coral)
    }

    private func resultKey(_ result: PhoneCooked) -> String {
        switch result {
        case .discovered(let recipe, _): "new-\(recipe.id)"
        case .known(let food): "known-\(food.id)-\(state.inventory.foods[food.id] ?? 0)"
        case .failed(let line): "failed-\(line)"
        case .refused: "refused"
        }
    }
}

/// What came out of the pot.
private struct PhoneCookedCard: View {
    let game: PhoneCompanion
    let result: PhoneCooked
    @State private var shown = false

    var body: some View {
        content
            .scaleEffect(shown ? 1 : 0.9)
            .opacity(shown ? 1 : 0)
            .onAppear { withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { shown = true } }
    }

    @ViewBuilder private var content: some View {
        switch result {
        case .discovered(let recipe, let dish):
            card(PhoneTheme.amber, eyebrow: loc("Nouvelle recette ! · \(game.state.recipes.count) / \(game.catalog.recipes.count)"),
                 emoji: dish.emoji, title: game.text(dish.name),
                 detail: ingredients(recipe) + " · " + loc("+\(Rewards.recipeXP) XP"))
                .overlay(alignment: .topTrailing) {
                    Text("✨").font(.system(size: u(22))).offset(x: u(-8), y: u(-10))
                }
        case .known(let dish):
            card(PhoneTheme.mint, eyebrow: loc("Recette connue"), emoji: dish.emoji, title: game.text(dish.name),
                 detail: loc("Une portion de plus dans le placard."))
        case .failed(let line):
            card(PhoneTheme.coral, eyebrow: loc("Plat raté…"), emoji: "🫠", title: loc("Une drôle de bouillie"), detail: line)
        case .refused(let refusal):
            card(PhoneTheme.dim, eyebrow: loc("Marmite en pause"), emoji: refusal == .asleep ? "😴" : "🤔",
                 title: refusal == .asleep ? loc("Il dort. On cuisinera à son réveil.") : loc("Il manque quelque chose."),
                 detail: nil)
        }
    }

    private func ingredients(_ recipe: Recipe) -> String {
        recipe.ingredients.compactMap { game.catalog.food($0)?.emoji }.joined(separator: " + ")
    }

    private func card(_ tint: Color, eyebrow: String, emoji: String, title: String, detail: String?) -> some View {
        HStack(spacing: u(12)) {
            Text(emoji).font(.system(size: u(34)))
                .frame(width: u(56), height: u(56))
                .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: u(14), style: .continuous))
            VStack(alignment: .leading, spacing: u(3)) {
                Text(eyebrow).phoneEyebrow(tint)
                Text(title).font(.system(size: u(14), weight: .bold)).fixedSize(horizontal: false, vertical: true)
                if let detail {
                    Text(detail).font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .phoneTile(tint)
        .accessibilityElement(children: .combine)
    }
}

/// The recipes found, with what goes in; the others as secrets, with how many dishes they take.
private struct PhoneRecipeBook: View {
    let game: PhoneCompanion
    /// What is in the pot now, to show which recipes it leads to.
    let pot: [Food]
    /// Fills the pot with a recipe's ingredients.
    let prepare: ([Food]) -> Void

    var body: some View {
        let recipes = game.catalog.recipes
        let found = game.state.recipes
        VStack(alignment: .leading, spacing: u(8)) {
            HStack {
                Text(loc("Carnet de recettes")).phoneEyebrow(PhoneTheme.soft)
                Spacer()
                Text("\(found.count) / \(recipes.count)").font(.system(size: u(11), weight: .semibold)).monospacedDigit()
                    .foregroundStyle(PhoneTheme.soft)
            }
            .padding(.top, u(4))
            Text(loc("Chaque recette secrète montre un ingrédient. À toi de trouver les autres !"))
                .font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft)
            if recipes.isEmpty {
                Text(loc("Pas encore de recettes à découvrir."))
                    .font(.callout).foregroundStyle(PhoneTheme.soft)
            }
            // Ready to make first, then the ones on the right track, then the rest
            ForEach(recipes.sorted { rank($0, found) < rank($1, found) }) { recipe in
                row(recipe, known: found.contains(recipe.id))
            }
        }
    }

    private func rank(_ recipe: Recipe, _ found: [String]) -> Int {
        let ready = hasAll(recipe)
        switch (found.contains(recipe.id), ready) {
        case (false, true): return 0
        case (true, true): return 1
        case (false, false): return 2
        case (true, false): return 3
        }
    }

    private func foods(_ recipe: Recipe) -> [Food] { recipe.ingredients.compactMap { game.catalog.food($0) } }

    /// Every portion the recipe needs is in the cupboard.
    private func hasAll(_ recipe: Recipe) -> Bool {
        var need: [String: Int] = [:]
        recipe.ingredients.forEach { need[$0, default: 0] += 1 }
        return need.allSatisfy { (game.state.inventory.foods[$0.key] ?? 0) >= $0.value }
    }

    @ViewBuilder private func row(_ recipe: Recipe, known: Bool) -> some View {
        let ready = hasAll(recipe)
        let dish = game.catalog.food(recipe.result)
        let ingredients = foods(recipe)
        HStack(spacing: u(10)) {
            Text(known ? (dish?.emoji ?? "🍽️") : "🔒").font(.system(size: u(22)))
                .frame(width: u(40), height: u(40))
                .background(.white.opacity(known ? 0.08 : 0.04), in: RoundedRectangle(cornerRadius: u(10), style: .continuous))
            VStack(alignment: .leading, spacing: u(2)) {
                Text(known ? (dish.map { game.text($0.name) } ?? "") : loc("Recette secrète"))
                    .font(.system(size: u(13), weight: .semibold)).foregroundStyle(known ? .white : PhoneTheme.soft)
                if known {
                    Text(ingredients.map { "\($0.emoji) \(game.text($0.name))" }.joined(separator: " + "))
                        .font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft).lineLimit(2)
                } else if let clue = ingredients.first {
                    // One ingredient shown, the others hidden
                    Text(([ "\(clue.emoji) \(game.text(clue.name))" ] + Array(repeating: "❓", count: ingredients.count - 1))
                        .joined(separator: " + "))
                        .font(.system(size: u(11))).foregroundStyle(PhoneTheme.soft).lineLimit(2)
                }
                if ready {
                    Text(known ? loc("Tu as tout pour la refaire") : loc("Tu as déjà tous les ingrédients !"))
                        .font(.system(size: u(11), weight: .semibold)).foregroundStyle(PhoneTheme.mint)
                }
            }
            Spacer(minLength: 0)
            if known, ready {
                Button { prepare(ingredients) } label: {
                    Text(loc("Préparer")).font(.system(size: u(12), weight: .bold)).foregroundStyle(.black)
                        .padding(.horizontal, u(10)).frame(height: u(30))
                        .background(PhoneTheme.amber, in: Capsule())
                }
                .buttonStyle(PhonePressStyle())
            } else if !known, let clue = ingredients.first, (game.state.inventory.foods[clue.id] ?? 0) > 0, pot.isEmpty {
                Button { prepare([clue]) } label: {
                    Text(loc("Commencer")).font(.system(size: u(12), weight: .semibold))
                        .padding(.horizontal, u(10)).frame(height: u(30))
                        .background(.white.opacity(0.1), in: Capsule())
                }
                .buttonStyle(PhonePressStyle())
            }
        }
        .phoneTile(known ? PhoneTheme.mint : (ready ? PhoneTheme.amber : nil), padding: u(10))
        .accessibilityElement(children: .combine)
    }
}

/// How far a pot is from a recipe.
enum PhoneKitchenClue {
    /// How many ingredients the recipe still needs, or nil when the pot holds something it does not.
    static func missing(_ pot: [String], in recipe: Recipe) -> Int? {
        var left = recipe.ingredients
        for id in pot {
            guard let i = left.firstIndex(of: id) else { return nil }
            left.remove(at: i)
        }
        return left.count
    }
}
