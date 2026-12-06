import CloudKit
import JalonsLecture
import JalonsSnapshot
import UserNotifications

/// Témoin de la Tâche 1 du plan de la phase 5, retiré à la Tâche 5 : l'autorisation des notifications, le délégué qui
/// les montre au premier plan, et l'abonnement aux attentes de la spec (§ 4), enregistré après le démarrage du modèle.
/// Seulement en marche normale : un `CKContainer` sans droits iCloud fait planter le processus.
enum Temoin {
    static let abonnementID = "jalons-attentes"

    static func demarrer() async {
        UNUserNotificationCenter.current().delegate = DelegueNotificationsTemoin.partage
        let accordee = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        let reglages = await UNUserNotificationCenter.current().notificationSettings()
        Journal.partage.ecrire("notifications", "autorisation=\(accordee ? "accordee" : "refusee") statut=\(reglages.authorizationStatus.rawValue)")
        await abonner()
    }

    static func abonnement() -> CKQuerySubscription {
        let abonnement = CKQuerySubscription(recordType: CloudSchema.Attente.type, predicate: NSPredicate(value: true),
                                             subscriptionID: abonnementID, options: [.firesOnRecordCreation])
        abonnement.zoneID = CKRecordZone.ID(zoneName: CloudSchema.zone, ownerName: CKCurrentUserDefaultName)
        let info = CKSubscription.NotificationInfo()
        info.alertLocalizationKey = "ATTENTE_ALERTE"
        info.alertLocalizationArgs = [CloudSchema.Attente.titreFeuille, CloudSchema.Attente.question]
        info.soundName = "default"
        info.desiredKeys = [CloudSchema.Attente.feuille, CloudSchema.Attente.titreFeuille, CloudSchema.Attente.question]
        info.shouldSendMutableContent = true
        info.shouldSendContentAvailable = true
        abonnement.notificationInfo = info
        return abonnement
    }

    private static func abonner() async {
        let base = CKContainer(identifier: CloudSchema.container).privateCloudDatabase
        do {
            let resultats = try await base.modifySubscriptions(saving: [abonnement()], deleting: []).saveResults
            guard let resultat = resultats[abonnementID] else {
                Journal.partage.ecrire("abonnement-attentes", "echec erreur=sans_reponse")
                return
            }
            if case .failure(let erreur) = resultat {
                Journal.partage.ecrire("abonnement-attentes", "echec erreur=\(nom(CloudKitSourceZone.erreur(erreur)))")
                return
            }
            let tous = try await base.allSubscriptions()
            let liste = tous.prefix(5).map { "sub=\($0.subscriptionID):\($0 is CKQuerySubscription ? "requete" : $0 is CKRecordZoneSubscription ? "zone" : "autre")" }
            Journal.partage.ecrire("abonnement-attentes", (["etat=enregistre", "total=\(tous.count)"] + liste).joined(separator: " "))
        } catch {
            Journal.partage.ecrire("abonnement-attentes", "echec erreur=\(nom(CloudKitSourceZone.erreur(error)))")
        }
    }

    private static func nom(_ erreur: ErreurLecture) -> String {
        switch erreur {
        case .jetonPerime: "jetonPerime"
        case .zoneAbsente: "zoneAbsente"
        case .compteAbsent: "compteAbsent"
        case .passagere(let code): "passagere " + code
        case .definitive(let code): "definitive " + code
        }
    }
}

/// Montre les notifications au premier plan, comme l'essai de la phase 1.
final class DelegueNotificationsTemoin: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let partage = DelegueNotificationsTemoin()

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        Journal.partage.ecrire("notification-premier-plan", "presentation=banner,list,sound")
        completionHandler([.banner, .list, .sound])
    }
}
