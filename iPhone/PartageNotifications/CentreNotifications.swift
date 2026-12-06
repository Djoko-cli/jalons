import JalonsLecture
import UserNotifications

/// Où en est l'autorisation des notifications de l'app.
enum AutorisationNotifications: Sendable, Equatable {
    case accordee, refusee, nonDecidee
}

/// Le centre de notifications du système, vu par l'app et par l'extension de notification : l'autorisation, les
/// notifications déjà livrées et leur retrait. Compilé dans les deux cibles.
enum CentreNotifications {
    static func autorisation() async -> AutorisationNotifications {
        let reglages = await UNUserNotificationCenter.current().notificationSettings()
        switch reglages.authorizationStatus {
        case .notDetermined: return .nonDecidee
        case .denied: return .refusee
        case .authorized, .provisional, .ephemeral: return .accordee
        @unknown default: return .nonDecidee
        }
    }

    /// Montre la demande du système ; vrai si l'autorisation est accordée. Une erreur de la demande vaut un refus.
    static func demanderAutorisation() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Les notifications livrées : leur identifiant, l'attente qu'elles annoncent (par la charge de CloudKit) et leur date.
    static func livrees() async -> [NotificationLivree] {
        await UNUserNotificationCenter.current().deliveredNotifications().map { livree in
            NotificationLivree(identifiant: livree.request.identifier,
                               nomAttente: NotificationsAttente.lire(livree.request.content.userInfo)?.nomAttente,
                               date: livree.date)
        }
    }

    static func retirer(_ identifiants: [String]) {
        guard !identifiants.isEmpty else { return }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: identifiants)
    }
}
