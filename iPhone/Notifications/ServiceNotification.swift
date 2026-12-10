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
    /// Protège `livraison` et `entrante` : le garde de livraison unique, partagé par les deux chemins.
    private let verrou = NSLock()
    private var livraison: ((UNNotificationContent) -> Void)?
    private var original: UNNotificationContent?
    private var entrante: NotificationEntrante?

    override func didReceive(_ request: UNNotificationRequest,
                             withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        let notification = NotificationsAttente.lireEntrante(request.content.userInfo)
        verrou.lock()
        livraison = contentHandler
        original = request.content
        entrante = notification
        verrou.unlock()
        let journal = self.journal
        let fichier = (JournalFichier.dossierDuGroupe(Self.groupe) ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("jalons-zone.json")
        Task {
            let contenu = await TraitementNotification.traiter(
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
            self.livrerUneFois(contenu: contenu, par: "lecture")
        }
    }

    /// À l'expiration : le texte et le niveau composés par la fonction pure, sans lecture de la zone.
    override func serviceExtensionTimeWillExpire() {
        verrou.lock()
        let recue = entrante
        verrou.unlock()
        livrerUneFois(contenu: TraitementNotification.deSecours(recue), par: "expiration")
    }

    /// Le seul endroit qui rend le contenu : le premier appel prend la livraison, les suivants ne font rien.
    private func livrerUneFois(contenu: ContenuNotification, par origine: String) {
        verrou.lock()
        let aLivrer = livraison
        let original = original
        livraison = nil
        verrou.unlock()
        guard let aLivrer, let original else { return }
        journal.ecrire("livraison", "par=\(origine) texte=\(contenu.texte == nil ? "non" : "oui") niveau=\(contenu.niveau?.rawValue ?? "aucun")")
        aLivrer(Self.contenu(original, contenu))
    }

    /// Un texte rendu remplace le corps (titre vide) ; un niveau rendu se pose (`passif` : ni son ni écran allumé) ; sans
    /// l'un ni l'autre, le contenu de CloudKit reste tel quel.
    private static func contenu(_ original: UNNotificationContent, _ contenu: ContenuNotification) -> UNNotificationContent {
        guard contenu.texte != nil || contenu.niveau != nil,
              let copie = original.mutableCopy() as? UNMutableNotificationContent else { return original }
        if let texte = contenu.texte {
            copie.title = ""
            copie.body = texte
        }
        switch contenu.niveau {
        case .passif?: copie.interruptionLevel = .passive
        case .actif?: copie.interruptionLevel = .active
        case nil: break
        }
        return copie
    }
}
