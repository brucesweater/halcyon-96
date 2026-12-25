import UserNotifications

/// At most one gentle reminder a day: the pet getting hungry, or a letter waiting.
/// Only after the user says yes (asked once, after the first egg hatches). The app schedules it
/// when it goes to the background, and the widget again after Feed or Play.
enum Reminders {
    private static let id = "halcyon.daily"

    /// The user's yes or no, kept in the App Group so the widget sees it too (the app writes it).
    static var enabled: Bool {
        get { PetVault.defaults.bool(forKey: "reminders") }
        set { PetVault.defaults.set(newValue, forKey: "reminders") }
    }

    /// Asks iOS for permission. `done` runs on the main thread with the answer.
    static func ask(_ done: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in
            DispatchQueue.main.async { done(ok) }
        }
    }

    /// Replaces the one pending reminder.
    static func schedule(pet: Pet?, pace: Double) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard enabled else { return }

        let content = UNMutableNotificationContent()
        content.title = "Halcyon 96"
        let cal = Calendar.current
        let now = Date()
        let tomorrowEvening = cal.date(bySettingHour: 18, minute: 0, second: 0, of: cal.date(byAdding: .day, value: 1, to: now)!)!
        var when = tomorrowEvening
        content.body = T("A new letter is waiting in Halcyon Mail.")
        if let pet {
            let hungry = pet.hungryAt(pace: pace)
            if hungry < tomorrowEvening {
                when = hungry
                content.body = T("{0} is getting hungry. A snack would be nice.", pet.design.name)
            }
        }
        // Never sooner than two hours from now, and never at night.
        when = awake(max(when, now.addingTimeInterval(2 * 3600)))
        // One a day: once today's reminder has gone off, the next one waits for tomorrow morning.
        let last = PetVault.defaults.double(forKey: "reminderAt")
        if last > 0, last <= now.timeIntervalSince1970, cal.isDate(Date(timeIntervalSince1970: last), inSameDayAs: when) {
            when = cal.date(bySettingHour: 9, minute: 0, second: 0, of: cal.date(byAdding: .day, value: 1, to: when)!)!
        }
        PetVault.defaults.set(when.timeIntervalSince1970, forKey: "reminderAt")
        let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: when)
        center.add(UNNotificationRequest(identifier: id, content: content,
                                         trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
    }

    /// Moves a time in the night (9 pm to 9 am) to 9 am.
    private static func awake(_ d: Date) -> Date {
        let cal = Calendar.current
        let h = cal.component(.hour, from: d)
        if h >= 21 { return cal.date(bySettingHour: 9, minute: 0, second: 0, of: cal.date(byAdding: .day, value: 1, to: d)!)! }
        if h < 9 { return cal.date(bySettingHour: 9, minute: 0, second: 0, of: d)! }
        return d
    }

    static func cancel() { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id]) }
}
