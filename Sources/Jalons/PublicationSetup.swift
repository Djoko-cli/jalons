import CloudKit
import Foundation
import JalonsSnapshot

/// Le branchement de la publication iCloud dans l'app : droits, identité, verrou, magasin, éditeur.
@MainActor
enum PublicationSetup {
    static func make(model: AppModel, options: LaunchOptions,
                     entitlements: () -> String? = { ICloudEntitlements.missingReason() },
                     identity: () -> String? = { MacIdentity.current() },
                     lock: () -> PublicationLock? = { PublicationLock.acquire(at: PublicationLock.defaultURL) },
                     store: () -> any PublicationStore = { CloudKitStore() },
                     journal: PublicationJournal? = PublicationJournal.standard,
                     window: Duration = ICloudPublisher.defaultWindow,
                     cle: @escaping () -> Result<CleAPNs, ProblemeCle> = { CleAPNs.charger(dossier: CleAPNs.dossierStandard) },
                     equipe: @escaping () -> String? = { EquipeSignature.lire() },
                     envoyeur: () -> any EnvoyeurAPNs = { ClientAPNs() })
        -> (publisher: ICloudPublisher?, offLine: String?, suivi: SuiviEnDirect?) {
        // Ordre fixe : aucun refus n'appelle `store()`, qui crée un `CKContainer` et ferait planter un processus sans droits.
        guard options.publishes else {
            return (nil, "Publication iCloud coupée : option de mise au point", nil)
        }
        if let reason = entitlements() {
            return refuse(journal, "iCloud indisponible, rien n'est publié : \(reason)", reason)
        }
        guard let mac = identity() else {
            let reason = "identité du Mac illisible"
            return refuse(journal, "iCloud indisponible, rien n'est publié : \(reason)", reason)
        }
        guard let held = lock() else {
            return refuse(journal, "iCloud : une autre Jalons publie déjà, rien n'est publié ici",
                          "une autre Jalons publie déjà")
        }
        let publisher = ICloudPublisher(store: store(), mac: mac,
                                        home: FileManager.default.homeDirectoryForCurrentUser.path,
                                        input: { [weak model] in model?.publicationInput }, journal: journal,
                                        window: window, holding: held)
        NotificationCenter.default.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { [weak publisher] _ in
            MainActor.assumeIsolated { publisher?.accountChanged() }
        }
        publisher.start()
        return (publisher, nil, nil)
    }

    private static func refuse(_ journal: PublicationJournal?, _ line: String, _ reason: String)
        -> (publisher: ICloudPublisher?, offLine: String?, suivi: SuiviEnDirect?) {
        journal?.write("refus", "raison=\(reason)")
        return (nil, line, nil)
    }
}
