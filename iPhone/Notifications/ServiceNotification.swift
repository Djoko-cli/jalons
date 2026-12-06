import CloudKit
import JalonsLecture
import UserNotifications
import WidgetKit

/// Témoin de la Tâche 1 du plan de la phase 5, remplacé à la Tâche 5 : la structure de la charge (clés seulement), le nom
/// de l'attente, une lecture de la zone bornée à 15 s, le rechargement des widgets, puis le contenu d'origine, livré une
/// seule fois (par la lecture ou par l'expiration).
final class ServiceNotification: UNNotificationServiceExtension, @unchecked Sendable {
    private let journal = JournalTemoin(nom: "jalons-notification.log")
    private let verrou = NSLock()
    private var livrer: ((UNNotificationContent) -> Void)?
    private var contenu: UNNotificationContent?

    override func didReceive(_ request: UNNotificationRequest,
                             withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        verrou.lock()
        livrer = contentHandler
        contenu = request.content
        verrou.unlock()
        let userInfo = request.content.userInfo
        journal.ecrire("notification", "structure=\(JournalTemoin.structure(userInfo))")
        let requete = CKNotification(fromRemoteNotificationDictionary: userInfo) as? CKQueryNotification
        journal.ecrire("notification", "attente=\(requete?.recordID?.recordName ?? "aucune") abonnement=\(requete?.subscriptionID ?? "aucun")")
        Task {
            journal.ecrire("lecture", await JournalTemoin.lireLaZone(delai: 15))
            WidgetCenter.shared.reloadAllTimelines()
            journal.ecrire("widgets", "etat=recharges")
            livrerUneFois(par: "lecture")
        }
    }

    override func serviceExtensionTimeWillExpire() {
        livrerUneFois(par: "expiration")
    }

    private func livrerUneFois(par origine: String) {
        verrou.lock()
        let livraison = livrer
        let aLivrer = contenu
        livrer = nil
        verrou.unlock()
        guard let livraison, let aLivrer else { return }
        journal.ecrire("livraison", "par=\(origine)")
        livraison(aLivrer)
    }
}
