import SwiftUI

/// Yumi on the iPhone: a companion of his own, with no link to the Mac (docs/plan-compagnon-iphone.md).
@main
struct YumiPhoneApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var phone = Phone()
    @State private var opening = true

    var body: some Scene {
        WindowGroup {
            ZStack(alignment: .top) {
                PhoneRootView(phone: phone)
                // On black, the island opens, he says hello and lands at his place on the Yumi tab;
                // its cover then goes
                if opening {
                    PhoneSplash(character: phone.character,
                                name: { nil },
                                reveal: { phone.revealed = true }) {
                        opening = false
                        // The opening played with his face: back to how the game says he is
                        phone.companion.refresh()
                    }
                    // Removed at once: by then it draws nothing
                    .transition(.identity)
                }
            }
            .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { _, phase in
            // His eyes follow only while the app is in front: the camera stops at once otherwise
            phone.watcher.setActive(phase == .active, phone: phone)
            // The game catches up with the time spent away, then follows the minutes
            phone.companion.setActive(phase == .active)
        }
    }
}

/// Everything Yumi has on the iPhone. Built once at launch; nothing is read or asked before the
/// person does something, and nothing at all while filming.
@MainActor
@Observable
final class Phone {
    let studio = StudioMode.isOn
    let character: PhoneCharacter
    /// The game: his needs, levels, cupboard and anecdotes.
    let companion: PhoneCompanion
    /// The screens' content shows once the opening is over.
    var revealed = false
    /// The tab shown.
    var tab: PhoneTab = .yumi
    /// The sounds of the character, as on the Mac (same key).
    var soundOn: Bool = UserDefaults.standard.object(forKey: "soundEnabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(soundOn, forKey: "soundEnabled") }
    }
    /// « Yumi te regarde »: his eyes follow the tilt of the iPhone (on by default)…
    var watchesOn: Bool = UserDefaults.standard.object(forKey: "phoneWatches") as? Bool ?? true {
        didSet { UserDefaults.standard.set(watchesOn, forKey: "phoneWatches"); watcher.update(phone: self) }
    }
    /// …or the face, with the camera (off by default; nothing is recorded).
    var watchesFace: Bool = UserDefaults.standard.bool(forKey: "phoneWatchesFace") {
        didSet { UserDefaults.standard.set(watchesFace, forKey: "phoneWatchesFace"); watcher.update(phone: self) }
    }
    @ObservationIgnored let watcher = PhoneWatcher()
    /// Filming mode for the next launch (the iPhone has no environment variables).
    var studioNextLaunch: Bool = StudioMode.isSetForNextLaunch() {
        didSet { StudioMode.setForNextLaunch(studioNextLaunch) }
    }

    init() {
        let character = PhoneCharacter()
        self.character = character
        companion = PhoneCompanion(studio: StudioMode.isOn, character: character)
        // The opening says hello (PhoneSplash): the screens do not greet a second time
        character.greetedAtLaunch()
        // Planned again at each launch, in the language of the moment
        PhoneMorningReminder.plan()
        #if DEBUG
        // `-YumiTab jeux` opens a tab at launch, to check it
        if let raw = UserDefaults.standard.string(forKey: "YumiTab"), let tab = PhoneTab(rawValue: raw) { self.tab = tab }
        #endif
    }
}
