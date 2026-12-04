import Foundation
import UserNotifications

/// « Ton anecdote du jour t'attend » every morning at 9, when the person said yes. Asked once,
/// at the end of the first anecdote; the settings can change it later.
@MainActor
enum PhoneMorningReminder {
    private static let key = "phoneMorningReminder"
    private static let id = "yumi.morning-anecdote"
    static let hour = 9

    /// Nil until the person answered.
    static var isOn: Bool? {
        get { UserDefaults.standard.object(forKey: key) as? Bool }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    static var undecided: Bool { isOn == nil }

    /// Asks the system once, then plans the reminder. False when notifications are refused.
    static func turnOn() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        isOn = granted
        if granted { plan() }
        return granted
    }

    static func decline() {
        isOn = false
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }

    /// Every day at 9:00, whatever was planned before.
    static func plan() {
        guard isOn == true else { return }
        let content = UNMutableNotificationContent()
        content.title = AppIdentity.characterName
        content.body = loc("Ton anecdote du jour t'attend ! Viens voir ce que j'ai trouvé.")
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: 0), repeats: true)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
