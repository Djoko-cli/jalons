import CloudKit
import Foundation
import JalonsCore
import JalonsSnapshot

/// Le branchement de la publication iCloud dans l'app : droits, identité, verrou, magasin, éditeur.
@MainActor
enum PublicationSetup {
    static func make(model: AppModel, options: LaunchOptions,
                     entitlements: () -> String? = { ICloudEntitlements.missingReason() },
                     identity: () -> String? = { MacIdentity.current() },
                     lock: () -> Result<PublicationLock, PublicationLock.Refus> = { PublicationLock.essayer(at: PublicationLock.defaultURL) },
                     store: () -> any PublicationStore = { CloudKitStore() },
                     journal: PublicationJournal? = PublicationJournal.standard,
                     window: Duration = ICloudPublisher.defaultWindow,
                     cle: @escaping () -> Result<CleAPNs, ProblemeCle> = { CleAPNs.charger(dossier: CleAPNs.dossierStandard) },
                     equipe: @escaping () -> String? = { EquipeSignature.lire() },
                     envoyeur: () -> any EnvoyeurAPNs = { ClientAPNs() },
                     presence: () -> PresenceMac = {
                         PresenceMac(inactivite: PresenceMac.inactiviteSysteme, verrouillee: PresenceMac.sessionVerrouillee)
                     },
                     reglages: UserDefaults = .standard,
                     entree: @escaping @MainActor (AppModel) -> PublicationInput? = { $0.publicationInput })
        -> (publisher: ICloudPublisher?, offLine: String?, suivi: SuiviEnDirect?, alertes: AlertesMac?) {
        // Ordre fixe : aucun refus n'appelle `store()`, qui crée un `CKContainer` et ferait planter un processus sans droits.
        guard options.publishes else {
            return (nil, "Publication iCloud coupée : option de mise au point", nil, nil)
        }
        if let reason = entitlements() {
            return refuse(journal, "iCloud indisponible, rien n'est publié : \(reason)", reason)
        }
        guard let mac = identity() else {
            let reason = "identité du Mac illisible"
            return refuse(journal, "iCloud indisponible, rien n'est publié : \(reason)", reason)
        }
        let held: PublicationLock
        switch lock() {
        case .success(let verrou): held = verrou
        case .failure(.tenu):
            return refuse(journal, "iCloud : une autre Jalons publie déjà, rien n'est publié ici",
                          "une autre Jalons publie déjà")
        case .failure(.inscriptible):
            let reason = "verrou de publication impossible à ouvrir"
            return refuse(journal, "iCloud : le verrou de publication est impossible à ouvrir, rien n'est publié ici", reason)
        }
        let magasin = store()
        // L'entrée du modèle, lue la même pour les alertes, l'éditeur et le suivi ; `entree` ne sert qu'aux tests.
        let lire: @MainActor () -> PublicationInput? = { [weak model] in model.flatMap { entree($0) } }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        // Les alertes naissent après tous les gardes, avant l'éditeur qui publie leur alerte voulue.
        let alertes = AlertesMac(presence: presence(), mac: mac, home: home,
                                 input: lire, reglages: reglages,
                                 journal: journal)
        let publisher = ICloudPublisher(store: magasin, mac: mac, home: home,
                                        input: { AlertesMac.avecAlerte(lire(), alertes.voulue) },
                                        journal: journal, window: window, holding: held)
        NotificationCenter.default.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { [weak publisher] _ in
            MainActor.assumeIsolated { publisher?.accountChanged() }
        }
        publisher.start()
        // Le suivi naît après l'éditeur, avec le même magasin : aucun refus n'en crée un.
        let suivi = SuiviEnDirect(lecteur: magasin, envoyeur: envoyeur(), cle: cle, equipe: equipe, mac: mac, home: home,
                                  input: lire, journal: journal)
        suivi.start()
        alertes.start()
        return (publisher, nil, suivi, alertes)
    }

    private static func refuse(_ journal: PublicationJournal?, _ line: String, _ reason: String)
        -> (publisher: ICloudPublisher?, offLine: String?, suivi: SuiviEnDirect?, alertes: AlertesMac?) {
        journal?.write("refus", "raison=\(reason)")
        return (nil, line, nil, nil)
    }
}
