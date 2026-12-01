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
        TabView(selection: $phone.tab) {
            ForEach(PhoneTab.allCases) { tab in
                Tab(tab.title, systemImage: tab.symbol, value: tab) {
                    screen(tab)
                }
            }
        }
        .tint(PhoneTheme.violet)
    }

    @ViewBuilder private func screen(_ tab: PhoneTab) -> some View {
        switch tab {
        case .yumi: PhoneYumiTab(phone: phone)
        default: PhoneSoonTab(tab: tab)
        }
    }
}

/// The Yumi tab: him, big, with what he has to say. Settings behind the gear.
struct PhoneYumiTab: View {
    let phone: Phone
    @State private var settings = false

    var body: some View {
        ZStack {
            PhoneTheme.background
            VStack(spacing: 0) {
                HStack {
                    Text(AppIdentity.characterName).font(.system(size: u(26), weight: .bold))
                    Spacer()
                    Button { settings = true } label: {
                        Image(systemName: "gearshape.fill").font(.system(size: u(15), weight: .semibold))
                            .foregroundStyle(.white).frame(width: u(34), height: u(28))
                            .background(.white.opacity(0.1), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(loc("Réglages")))
                }
                .padding(.horizontal, u(18)).padding(.top, u(2))
                .phoneReveal(phone.revealed, step: 1)
                Spacer()
                PhoneYumi(character: phone.character, size: u(170), showsRemark: true)
                Spacer()
            }
        }
        .sheet(isPresented: $settings) { PhoneSettingsView(phone: phone) }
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

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(loc("Sons"), isOn: $phone.soundOn)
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
