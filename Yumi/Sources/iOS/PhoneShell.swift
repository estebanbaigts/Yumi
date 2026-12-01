import SwiftUI

/// The five tabs of the companion (the mockups of `design/refonte-ile/compagnon.html`).
enum PhoneTab: String, CaseIterable, Identifiable, Hashable {
    case yumi, placard, jeux, garderobe, carnet

    var id: String { rawValue }

    var title: String {
        switch self {
        case .yumi: AppIdentity.characterName
        case .placard: loc("Placard")
        case .jeux: loc("Jeux")
        case .garderobe: loc("Garde-robe")
        case .carnet: loc("Carnet")
        }
    }

    var symbol: String {
        switch self {
        case .yumi: "face.smiling"
        case .placard: "fork.knife"
        case .jeux: "gamecontroller"
        case .garderobe: "tshirt"
        case .carnet: "book.closed"
        }
    }

    /// What the tab will hold, said by Yumi until it is built.
    var soon: String {
        switch self {
        case .yumi: ""
        case .placard: loc("Bientôt, mon placard : plein de plats à goûter, et tu découvriras ce que j'adore.")
        case .jeux: loc("Bientôt, des jeux rien que pour nous deux.")
        case .garderobe: loc("Bientôt, ma garde-robe : chapeaux, lunettes, écharpes… J'ai hâte.")
        case .carnet: loc("Bientôt, mon carnet : mes niveaux, mes évolutions et tout ce que je t'ai appris.")
        }
    }
}

struct PhoneRootView: View {
    @Bindable var phone: Phone

    var body: some View {
        ZStack {
            TabView(selection: $phone.tab) {
                ForEach(PhoneTab.allCases) { tab in
                    Tab(tab.title, systemImage: tab.symbol, value: tab) {
                        screen(tab)
                    }
                }
            }
            .tint(PhoneTheme.violet)
            // He evolved: a moment of his own, over every tab
            if let change = phone.companion.evolving {
                PhoneEvolutionMoment(change: change) { phone.companion.endEvolution() }
                    .id(change.id)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: phone.companion.evolving)
    }

    @ViewBuilder private func screen(_ tab: PhoneTab) -> some View {
        switch tab {
        case .yumi: PhoneHomeView(phone: phone)
        case .carnet: PhoneJournalView(phone: phone)
        default: PhoneSoonTab(tab: tab)
        }
    }
}

/// A tab not built yet: a Yumi of its own says what is coming.
struct PhoneSoonTab: View {
    let tab: PhoneTab

    var body: some View {
        ZStack {
            PhoneTheme.background
            VStack(spacing: u(14)) {
                PhoneMiniYumi(state: .idle, mood: .curious).frame(width: u(110), height: u(110))
                Text(tab.title).font(.system(size: u(22), weight: .bold))
                Text(tab.soon)
                    .font(.callout).foregroundStyle(PhoneTheme.soft)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, u(30))
            }
        }
    }
}

/// The few settings left: his sounds and what his eyes follow.
struct PhoneSettingsView: View {
    @Bindable var phone: Phone
    @Environment(\.dismiss) private var dismiss
    @State private var morning = PhoneMorningReminder.isOn == true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(loc("Sons"), isOn: $phone.soundOn)
                    Toggle(loc("Rappel de l'anecdote, chaque matin à 9 h"), isOn: Binding(
                        get: { morning },
                        set: { on in
                            morning = on
                            if on { Task { morning = await PhoneMorningReminder.turnOn() } } else { PhoneMorningReminder.decline() }
                        }))
                }
                Section {
                    Toggle(loc("Mes yeux suivent ton iPhone"), isOn: $phone.watchesOn)
                    if phone.watchesOn {
                        Toggle(loc("Suivre ton visage (caméra)"), isOn: $phone.watchesFace)
                    }
                } footer: {
                    Text(loc("Rien n'est enregistré, et la caméra s'arrête dès que je ne suis plus à l'écran."))
                }
                #if DEBUG
                Section {
                    Toggle(loc("Mode tournage au prochain lancement"), isOn: $phone.studioNextLaunch)
                }
                #endif
            }
            .navigationTitle(loc("Réglages"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(loc("OK")) { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
