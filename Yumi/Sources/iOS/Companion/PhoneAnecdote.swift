import SwiftUI

/// Today's anecdote as a conversation (screen 2 of `design/refonte-ile/compagnon.html`): Yumi
/// asks you to guess, tells the story bit by bit, and you answer with the choices he gives.
/// When yesterday's quiz is waiting, it comes first.
struct PhoneAnecdoteView: View {
    let game: PhoneCompanion
    @Environment(\.dismiss) private var dismiss

    @State private var lines: [PhoneChatLine] = []
    @State private var choices: [PhoneChoice] = []
    @State private var typing = false
    @State private var started = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: u(8)) {
                        ForEach(lines) { line in
                            PhoneChatBubble(line: line).id(line.id)
                                .transition(.asymmetric(insertion: .scale(scale: 0.9, anchor: line.mine ? .bottomTrailing : .bottomLeading)
                                    .combined(with: .opacity), removal: .opacity))
                        }
                        if typing { PhoneTypingDots().id("typing") }
                        Color.clear.frame(height: u(4)).id("end")
                    }
                    .padding(u(14))
                }
                .onChange(of: lines.count) { _, _ in withAnimation { scroll.scrollTo("end", anchor: .bottom) } }
                .onChange(of: typing) { _, _ in withAnimation { scroll.scrollTo("end", anchor: .bottom) } }
            }
            .safeAreaInset(edge: .bottom) { choiceBar }
            .scrollContentBackground(.hidden)
            .background(PhoneTheme.ink)
            .navigationTitle(loc("Anecdote du jour"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    PhoneMiniYumi(state: .idle, mood: .curious).frame(width: u(30), height: u(30))
                }
                ToolbarItem(placement: .confirmationAction) { Button(loc("Fermer")) { dismiss() } }
            }
        }
        .task {
            guard !started else { return }
            started = true
            await begin()
        }
    }

    @ViewBuilder private var choiceBar: some View {
        if !choices.isEmpty {
            VStack(spacing: u(7)) {
                ForEach(choices) { choice in
                    Button { pick(choice) } label: {
                        Text(choice.text).font(.system(size: u(13), weight: .semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, u(14)).padding(.vertical, u(10))
                            .overlay(Capsule().strokeBorder(.white.opacity(0.2), lineWidth: 1.5))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PhonePressStyle())
                }
            }
            .padding(.horizontal, u(14)).padding(.vertical, u(10))
            .background(PhoneTheme.ink)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: - The script

    private func begin() async {
        if let quiz = game.pendingQuiz() {
            await yumi(loc("Avant l'anecdote du jour : le quiz d'hier !"))
            await yumi("\(quiz.emoji) \(game.text(quiz.quiz.question))")
            offer(quiz.quiz.answers.enumerated().map { index, answer in
                PhoneChoice(text: game.text(answer)) { await answered(quiz, index: index) }
            })
            return
        }
        await tellToday()
    }

    private func answered(_ quiz: Anecdote, index: Int) async {
        let right = game.answerQuiz(index)
        if right {
            await yumi(loc("Bravo, tu as bien retenu !"))
            add(.reward(xp: Rewards.quizXP, coins: Rewards.quizCoins))
        } else {
            await yumi(loc("Eh non… C'était : \(game.text(quiz.quiz.answers[quiz.quiz.correct]))."))
            await yumi(loc("Pas grave, tu t'en souviendras maintenant."))
        }
        offer([PhoneChoice(text: loc("À l'anecdote d'aujourd'hui !")) { await tellToday() }])
    }

    private func tellToday() async {
        guard let anecdote = game.anecdoteOfTheDay() else {
            await yumi(loc("Tu as lu toutes mes anecdotes ! J'en prépare de nouvelles, promis."))
            return
        }
        if game.hasRead(anecdote) {
            add(.fact(emoji: anecdote.emoji, title: game.text(anecdote.title), text: game.text(anecdote.text)))
            await yumi(loc("Tu l'as déjà lue aujourd'hui. Reviens demain pour la suivante !"))
            return
        }
        await yumi(loc("Coucou ! J'ai une anecdote pour toi."))
        // After « : », French goes on in lowercase
        let question = game.text(anecdote.quiz.question)
        let asked = AppLanguage.current.hasPrefix("fr") ? question.prefix(1).lowercased() + question.dropFirst() : question
        await yumi(loc("Devine d'abord : \(asked)"))
        offer(anecdote.quiz.answers.enumerated().map { index, answer in
            PhoneChoice(text: game.text(answer)) { await guessed(anecdote, index: index) }
        })
    }

    private func guessed(_ anecdote: Anecdote, index: Int) async {
        if index == anecdote.quiz.correct {
            await yumi(loc("Exactement ! Bien joué."))
        } else {
            await yumi(loc("Pas tout à fait… Écoute ça."))
        }
        for sentence in Self.sentences(game.text(anecdote.text)) { await yumi(sentence) }
        add(.fact(emoji: anecdote.emoji, title: game.text(anecdote.title), text: nil))
        offer([
            PhoneChoice(text: loc("Trop fort !")) { await finish(anecdote, reply: loc("Hein que c'est fou ?")) },
            PhoneChoice(text: loc("Je le savais déjà")) { await finish(anecdote, reply: loc("Pfff, tu sais tout, toi. Demain, je te colle.")) },
            PhoneChoice(text: loc("Encore une !")) { await finish(anecdote, reply: loc("Une par jour, c'est la règle ! Ça te laisse le temps de la raconter.")) },
        ])
    }

    private func finish(_ anecdote: Anecdote, reply: String) async {
        await yumi(reply)
        game.read(anecdote)
        add(.reward(xp: Rewards.anecdoteXP, coins: Rewards.anecdoteCoins))
        await yumi(loc("Je te pose la question demain. Retiens bien !"))
        guard PhoneMorningReminder.undecided else { return }
        await yumi(loc("Je peux te prévenir chaque matin quand la nouvelle est prête ?"))
        offer([
            PhoneChoice(text: loc("Oui, préviens-moi")) {
                let on = await PhoneMorningReminder.turnOn()
                await yumi(on ? loc("Super, à demain matin !") : loc("D'accord. Tu pourras changer d'avis dans les réglages."))
            },
            PhoneChoice(text: loc("Non merci")) {
                PhoneMorningReminder.decline()
                await yumi(loc("Pas de souci. Je t'attends ici."))
            },
        ])
    }

    // MARK: - Pieces of the script

    private func yumi(_ text: String) async {
        withAnimation(.easeOut(duration: 0.2)) { typing = true }
        // A little longer for a longer sentence, as if he typed it
        try? await Task.sleep(for: .milliseconds(450 + min(900, text.count * 12)))
        withAnimation(.easeOut(duration: 0.2)) { typing = false }
        add(.yumi(text))
    }

    private func add(_ kind: PhoneChatLine.Kind) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { lines.append(PhoneChatLine(kind: kind)) }
    }

    private func offer(_ choices: [PhoneChoice]) {
        withAnimation(.spring(duration: 0.3)) { self.choices = choices }
    }

    private func pick(_ choice: PhoneChoice) {
        withAnimation(.spring(duration: 0.25)) { choices = [] }
        add(.mine(choice.text))
        Task { await choice.then() }
    }

    /// The story, one sentence per bubble (after « . », « ! », « ? » or « … »).
    static func sentences(_ text: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        for character in text {
            current.append(character)
            if ".!?…".contains(character) {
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

struct PhoneChoice: Identifiable {
    let id = UUID()
    let text: String
    let then: @MainActor () async -> Void
}

struct PhoneChatLine: Identifiable {
    enum Kind {
        case yumi(String)
        case mine(String)
        case fact(emoji: String, title: String, text: String?)
        case reward(xp: Int, coins: Int)
    }

    let id = UUID()
    let kind: Kind

    var mine: Bool { if case .mine = kind { true } else { false } }
}

struct PhoneChatBubble: View {
    let line: PhoneChatLine

    var body: some View {
        switch line.kind {
        case .yumi(let text):
            Text(text).font(.system(size: u(14)))
                .padding(.horizontal, u(12)).padding(.vertical, u(9))
                .background(.white.opacity(0.1), in: UnevenRoundedRectangle(topLeadingRadius: u(18), bottomLeadingRadius: u(6),
                                                                             bottomTrailingRadius: u(18), topTrailingRadius: u(18)))
                .frame(maxWidth: u(250), alignment: .leading)
        case .mine(let text):
            Text(text).font(.system(size: u(14)))
                .padding(.horizontal, u(12)).padding(.vertical, u(9))
                .background(YumiRGB(hex: 0x3A5FCC).color, in: UnevenRoundedRectangle(topLeadingRadius: u(18), bottomLeadingRadius: u(18),
                                                                                    bottomTrailingRadius: u(6), topTrailingRadius: u(18)))
                .frame(maxWidth: .infinity, alignment: .trailing)
        case .fact(let emoji, let title, let text):
            VStack(alignment: .leading, spacing: u(6)) {
                Text(loc("Le savais-tu ?")).phoneEyebrow(PhoneTheme.amber)
                HStack(alignment: .top, spacing: u(8)) {
                    Text(emoji).font(.system(size: u(24)))
                    Text(title).font(.system(size: u(15), weight: .bold))
                }
                if let text { Text(text).font(.system(size: u(13))).foregroundStyle(PhoneTheme.soft) }
            }
            .phoneTile(PhoneTheme.amber)
        case .reward(let xp, let coins):
            HStack(spacing: u(10)) {
                Text("🎉").font(.system(size: u(22)))
                Text(loc("+\(xp) XP · +\(coins) pièces")).font(.system(size: u(15), weight: .bold, design: .rounded))
            }
            .foregroundStyle(.black)
            .padding(.horizontal, u(16)).frame(height: u(44))
            .background(PhoneTheme.amber, in: Capsule())
            .frame(maxWidth: .infinity)
        }
    }
}

/// « … »: he is writing.
struct PhoneTypingDots: View {
    @State private var phase = false

    var body: some View {
        HStack(spacing: u(4)) {
            ForEach(0..<3) { index in
                Circle().fill(PhoneTheme.soft).frame(width: u(6), height: u(6))
                    .opacity(phase ? 1 : 0.3)
                    .animation(.easeInOut(duration: 0.5).repeatForever().delay(Double(index) * 0.15), value: phase)
            }
        }
        .padding(.horizontal, u(12)).padding(.vertical, u(11))
        .background(.white.opacity(0.1), in: Capsule())
        .onAppear { phase = true }
        .accessibilityLabel(Text(loc("Yumi écrit…")))
    }
}
