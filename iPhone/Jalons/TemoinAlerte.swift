// Témoin de la Tâche 1 du plan 6b, retiré à la Tâche 4.
import CloudKit
import Foundation
import JalonsLecture
import JalonsSnapshot
import UIKit

/// L'essai témoin de l'alerte (plan 6b, Tâche 1). `-temoinAlerte` écrit une `Alerte` aux champs de I1 (valeurs inventées),
/// enregistre l'abonnement `jalons-alertes` de I2 dans l'environnement de la construction, et fait écrire le jeton
/// d'appareil de l'app en hexadécimal dans `Library/Caches/jeton-appareil.txt` du groupe (copié par le Mac, effacé à la
/// fin de l'essai). `-temoinAlerteFin` efface le fichier et l'`Alerte` témoin. Le journal ne porte jamais le jeton.
@MainActor
enum TemoinAlerte {
    static let abonnementID = "jalons-alertes"
    private static let zone = CKRecordZone.ID(zoneName: CloudSchema.zone, ownerName: CKCurrentUserDefaultName)
    private static let idAlerte = CKRecord.ID(recordName: "alerte-temoin", zoneID: zone)

    private static var cheminJeton: URL? {
        JournalFichier.dossierDuGroupe(Journal.groupe)?
            .appendingPathComponent("Caches", isDirectory: true)
            .appendingPathComponent("jeton-appareil.txt")
    }

    static var demande: Bool {
        Composition.arguments.fixture == nil && ProcessInfo.processInfo.arguments.contains("-temoinAlerte")
    }

    /// Appelé au lancement ; ne fait rien sans l'un des deux arguments, ni en mode `-fixture`.
    static func lancerSiDemande() {
        guard Composition.arguments.fixture == nil else { return }
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-temoinAlerte") {
            Task { await demarrer() }
        } else if arguments.contains("-temoinAlerteFin") {
            Task { await finir() }
        }
    }

    /// Le jeton d'appareil, en hexadécimal, dans un fichier créé en 600. Jamais au journal : un état seulement.
    static func ecrireJeton(_ jeton: Data) {
        guard let url = cheminJeton else {
            Journal.partage.ecrire("alerte-temoin", "fichier=echec etape=dossier")
            return
        }
        let hex = jeton.map { String(format: "%02x", $0) }.joined()
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? fm.removeItem(at: url)
            guard fm.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600]),
                  let poignee = FileHandle(forWritingAtPath: url.path) else {
                Journal.partage.ecrire("alerte-temoin", "fichier=echec etape=creation")
                return
            }
            try poignee.write(contentsOf: Data(hex.utf8))
            try poignee.close()
            Journal.partage.ecrire("alerte-temoin", "fichier=ecrit")
        } catch {
            Journal.partage.ecrire("alerte-temoin", "fichier=echec code=\((error as NSError).code)")
        }
    }

    private static func demarrer() async {
        let base = CKContainer(identifier: CloudSchema.container).privateCloudDatabase
        let enregistrement = await enregistrerAlerte(dans: base)
        let abonnement = await enregistrerAbonnement(dans: base)
        Journal.partage.ecrire("alerte-temoin", "enregistrement=\(enregistrement) abonnement=\(abonnement)")
    }

    /// L'`Alerte` témoin (nom fixe) : l'ancienne s'efface d'abord, pour que la nouvelle soit une création.
    private static func enregistrerAlerte(dans base: CKDatabase) async -> String {
        _ = try? await base.modifyRecords(saving: [], deleting: [idAlerte])
        let alerte = CKRecord(recordType: "Alerte", recordID: idAlerte)
        alerte["niveau"] = "passif"
        alerte["nombre"] = Int64(1)
        alerte["feuille"] = "feuille-temoin"
        alerte["titreFeuille"] = "Feuille témoin"
        alerte["question"] = "Question témoin ?"
        alerte["mac"] = "mac-temoin"
        alerte["depuis"] = Date()
        var code = await sauver(alerte, dans: base)
        if code == CKError.Code.zoneNotFound.rawValue {
            _ = try? await base.modifyRecordZones(saving: [CKRecordZone(zoneID: zone)], deleting: [])
            code = await sauver(alerte, dans: base)
        }
        return code == nil ? "enregistre" : "echec-\(code ?? 0)"
    }

    private static func sauver(_ alerte: CKRecord, dans base: CKDatabase) async -> Int? {
        do {
            let (resultats, _) = try await base.modifyRecords(saving: [alerte], deleting: [], savePolicy: .allKeys)
            switch resultats[idAlerte] {
            case .success?: return nil
            case .failure(let erreur)?: return (erreur as NSError).code
            case nil: return -1
            }
        } catch {
            return (error as NSError).code
        }
    }

    /// L'abonnement de I2 : `Alerte`, prédicat vrai, création seulement, texte `ALERTE` (titreFeuille, question), cinq
    /// `desiredKeys`, son `default`, contenu modifiable.
    static func abonnement() -> CKQuerySubscription {
        let abonnement = CKQuerySubscription(recordType: "Alerte", predicate: NSPredicate(value: true),
                                             subscriptionID: abonnementID, options: [.firesOnRecordCreation])
        abonnement.zoneID = zone
        let info = CKSubscription.NotificationInfo()
        info.alertLocalizationKey = "ALERTE"
        info.alertLocalizationArgs = ["titreFeuille", "question"]
        info.soundName = "default"
        info.desiredKeys = ["niveau", "nombre", "feuille", "titreFeuille", "question"]
        info.shouldSendMutableContent = true
        abonnement.notificationInfo = info
        return abonnement
    }

    private static func enregistrerAbonnement(dans base: CKDatabase) async -> String {
        do {
            let (resultats, _) = try await base.modifySubscriptions(saving: [abonnement()], deleting: [])
            switch resultats[abonnementID] {
            case .success?: return "enregistre"
            case .failure(let erreur)?: return "echec-\((erreur as NSError).code)"
            case nil: return "echec-sans-reponse"
            }
        } catch {
            return "echec-\((error as NSError).code)"
        }
    }

    private static func finir() async {
        var fichier = "absent"
        if let url = cheminJeton, FileManager.default.fileExists(atPath: url.path) {
            fichier = (try? FileManager.default.removeItem(at: url)) != nil ? "efface" : "echec"
        }
        var alerte = "absent"
        do {
            let base = CKContainer(identifier: CloudSchema.container).privateCloudDatabase
            let (_, resultats) = try await base.modifyRecords(saving: [], deleting: [idAlerte])
            switch resultats[idAlerte] {
            case .success?: alerte = "efface"
            case .failure(let erreur)?:
                alerte = (erreur as? CKError)?.code == .unknownItem ? "absent" : "echec-\((erreur as NSError).code)"
            case nil: alerte = "absent"
            }
        } catch {
            alerte = (error as? CKError)?.code == .zoneNotFound ? "absent" : "echec-\((error as NSError).code)"
        }
        Journal.partage.ecrire("alerte-temoin", "fin fichier=\(fichier) alerte=\(alerte)")
    }
}
