import UserNotifications

final class Notifications: NSObject, UNUserNotificationCenterDelegate {
    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func demander() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func envoyer(_ s: Surveillance) {
        let c = UNMutableNotificationContent()
        c.title = s.nom
        c.body = s.declencheur == .detecte ? "Ton appareil vient d’être détecté." : "Ton appareil est tout près."
        c.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: s.id.uuidString, content: c, trigger: nil))
    }

    /// Affiche aussi la notification quand l'app est à l'écran.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }
}
