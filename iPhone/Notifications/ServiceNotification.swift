import CloudKit
import Foundation
import JalonsLecture
import UserNotifications
import WidgetKit

/// L'extension de notification de l'attente (spec, § 4) : elle lit la zone (15 s au plus), retire les notifications
/// résolues, recharge les widgets, puis rend le contenu, une seule fois : par `didReceive` après son traitement, ou par
/// `serviceExtensionTimeWillExpire()`, la première des deux. Son journal ne porte ni texte de notification, ni titre,
/// ni question : des noms d'enregistrements, des comptes et des codes.
final class ServiceNotification: UNNotificationServiceExtension, @unchecked Sendable {
    private static let groupe = "group.io.github.djoko-cli.jalons"

    private let journal = JournalFichier(dossier: JournalFichier.dossierDuGroupe(ServiceNotification.groupe),
                                         nom: "jalons-notification.log")
    /// Protège `livraison` : le garde de livraison unique, partagé par les deux chemins.
    private let verrou = NSLock()
    private var livraison: ((UNNotificationContent) -> Void)?
    private var original: UNNotificationContent?
    /// Témoin du plan 6b (Tâche 1), remplacé à la Tâche 4 : le niveau `passif` lu dans les champs de la charge.
    private var passif = false

    override func didReceive(_ request: UNNotificationRequest,
                             withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        verrou.lock()
        livraison = contentHandler
        original = request.content
        passif = Self.niveau(request.content.userInfo) == "passif"
        verrou.unlock()
        journal.ecrire("alerte-temoin", "niveau=\(passif ? "passif" : "autre")")
        let notification = NotificationsAttente.lire(request.content.userInfo)
        let journal = self.journal
        let fichier = (JournalFichier.dossierDuGroupe(Self.groupe) ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("jalons-zone.json")
        Task {
            let texte = await TraitementNotification.traiter(
                notification,
                // Le conteneur CloudKit n'est créé qu'ici, dans la vraie exécution.
                rafraichir: {
                    await RafraichisseurPartage.rafraichir(source: CloudKitSourceZone(), fichier: fichier, ageMinimal: 0, delai: 15,
                                                           horloge: { Date() }, journal: { journal.ecrire($0, $1) })
                },
                livrees: { await CentreNotifications.livrees() },
                retirer: { CentreNotifications.retirer($0) },
                rechargerWidgets: { WidgetCenter.shared.reloadAllTimelines() },
                horloge: { Date() },
                journal: { journal.ecrire($0, $1) })
            self.livrerUneFois(texte: texte, par: "lecture")
        }
    }

    override func serviceExtensionTimeWillExpire() {
        livrerUneFois(texte: nil, par: "expiration")
    }

    /// Le seul endroit qui rend le contenu : le premier appel prend la livraison, les suivants ne font rien.
    private func livrerUneFois(texte: String?, par origine: String) {
        verrou.lock()
        let aLivrer = livraison
        let contenu = original
        let doitEtrePassif = passif
        livraison = nil
        verrou.unlock()
        guard let aLivrer, let contenu else { return }
        journal.ecrire("livraison", "par=\(origine) texte=\(texte == nil ? "non" : "oui")")
        aLivrer(Self.contenu(contenu, texte: texte, passif: doitEtrePassif))
    }

    /// Le champ `niveau` de la charge de CloudKit : `recordFields` d'une notification de requête (`ck` > `qry` > `af`),
    /// sinon le même chemin lu dans le dictionnaire.
    private static func niveau(_ userInfo: [AnyHashable: Any]) -> String? {
        if let requete = CKNotification(fromRemoteNotificationDictionary: userInfo) as? CKQueryNotification,
           let niveau = requete.recordFields?["niveau"] as? String { return niveau }
        let ck = userInfo["ck"] as? [String: Any]
        let champs = (ck?["qry"] as? [String: Any])?["af"] as? [String: Any]
        return champs?["niveau"] as? String
    }

    /// Un texte rendu remplace le corps (titre vide) ; sans texte, le contenu de CloudKit reste tel quel.
    private static func contenu(_ original: UNNotificationContent, texte: String?, passif: Bool) -> UNNotificationContent {
        guard texte != nil || passif, let copie = original.mutableCopy() as? UNMutableNotificationContent else { return original }
        if let texte {
            copie.title = ""
            copie.body = texte
        }
        if passif { copie.interruptionLevel = .passive }
        return copie
    }
}
