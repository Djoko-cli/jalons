// Témoin de la Tâche 1 du plan 6a, remplacé à la Tâche 6.
import ActivityKit
import CloudKit
import Foundation
import JalonsLecture
import JalonsSnapshot
import UIKit

/// L'essai témoin de l'Activité (plan 6a, Tâche 1). `-temoinActivite` démarre une Activité à jeton de push, écrit son
/// jeton dans `Library/Caches/jeton-activite.txt` du groupe d'apps (copié par le Mac, effacé à la fin de l'essai), puis
/// l'enregistrement `suivi` aux champs du plan, valeurs inventées sauf le jeton. `-temoinActiviteFin` termine les
/// Activités, efface le fichier et l'enregistrement. Le journal ne porte jamais le jeton : sa taille seule, et des codes.
@MainActor
enum TemoinActivite {
    private static let zone = CKRecordZone.ID(zoneName: CloudSchema.zone, ownerName: CKCurrentUserDefaultName)
    private static let idSuivi = CKRecord.ID(recordName: "suivi", zoneID: zone)

    private static var cheminJeton: URL? {
        JournalFichier.dossierDuGroupe(Journal.groupe)?
            .appendingPathComponent("Caches", isDirectory: true)
            .appendingPathComponent("jeton-activite.txt")
    }

    /// Appelé au lancement ; ne fait rien sans l'un des deux arguments, ni en mode `-fixture`.
    static func lancerSiDemande() {
        guard Composition.arguments.fixture == nil else { return }
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-temoinActivite") {
            Task { await demarrer() }
        } else if arguments.contains("-temoinActiviteFin") {
            Task { await finir() }
        }
    }

    /// Une Activité ne démarre qu'app au premier plan : attente de 15 s au plus.
    private static func attendrePremierPlan() async -> Bool {
        for _ in 0..<30 {
            if UIApplication.shared.applicationState == .active { return true }
            try? await Task.sleep(for: .milliseconds(500))
        }
        return false
    }

    private static func demarrer() async {
        guard await attendrePremierPlan() else {
            Journal.partage.ecrire("activite-temoin", "echec etape=premier-plan")
            return
        }
        let attributs = AttributsSuivi(titreFeuille: "Feuille témoin", feuille: "feuille-temoin", plan: "plan-temoin.md")
        let etat = AttributsSuivi.ContentState(etape: "enCours", phase: 6, plan: "a", tache: 1, taches: 9,
                                               titreTache: "Tâche témoin", cochees: 0, cases: 11,
                                               calculeLe: Date().timeIntervalSince1970.rounded())
        let activite: Activity<AttributsSuivi>
        do {
            activite = try Activity.request(attributes: attributs,
                                            content: ActivityContent(state: etat, staleDate: Date().addingTimeInterval(3_600)),
                                            pushType: .token)
        } catch {
            Journal.partage.ecrire("activite-temoin", "echec etape=demarrage code=\((error as NSError).code)")
            return
        }
        Journal.partage.ecrire("activite-temoin", "demarree")
        for await jeton in activite.pushTokenUpdates {
            let hex = jeton.map { String(format: "%02x", $0) }.joined()
            guard ecrireJeton(hex) else { return }
            Journal.partage.ecrire("activite-temoin", "jeton octets=\(jeton.count)")
            await enregistrerSuivi(jeton: hex, activite: activite.id)
            return
        }
    }

    private static func ecrireJeton(_ hex: String) -> Bool {
        guard let url = cheminJeton else {
            Journal.partage.ecrire("activite-temoin", "echec etape=fichier")
            return false
        }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(hex.utf8).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return true
        } catch {
            Journal.partage.ecrire("activite-temoin", "echec etape=fichier code=\((error as NSError).code)")
            return false
        }
    }

    /// L'enregistrement `suivi`, écrasé s'il existe. Sans la zone (un environnement neuf), elle se crée une fois.
    private static func enregistrerSuivi(jeton: String, activite: String) async {
        let base = CKContainer(identifier: CloudSchema.container).privateCloudDatabase
        let enregistrement = CKRecord(recordType: "Suivi", recordID: idSuivi)
        enregistrement["jeton"] = jeton
        enregistrement["feuille"] = "feuille-temoin"
        enregistrement["mac"] = "mac-temoin"
        enregistrement["plan"] = "plan-temoin.md"
        enregistrement["debut"] = Date()
        enregistrement["environnement"] = "development"
        enregistrement["activite"] = activite
        var code = await sauver(enregistrement, dans: base)
        if code == CKError.Code.zoneNotFound.rawValue {
            do {
                _ = try await base.modifyRecordZones(saving: [CKRecordZone(zoneID: zone)], deleting: [])
                Journal.partage.ecrire("suivi", "zone=creee")
            } catch {
                Journal.partage.ecrire("suivi", "zone=echec erreur=\((error as NSError).code)")
            }
            code = await sauver(enregistrement, dans: base)
        }
        Journal.partage.ecrire("suivi", code == nil ? "etat=enregistre" : "etat=echec erreur=\(code ?? 0)")
    }

    /// Nil si l'enregistrement est sauvé, sinon le code de l'erreur.
    private static func sauver(_ enregistrement: CKRecord, dans base: CKDatabase) async -> Int? {
        do {
            let (resultats, _) = try await base.modifyRecords(saving: [enregistrement], deleting: [], savePolicy: .allKeys)
            switch resultats[idSuivi] {
            case .success?: return nil
            case .failure(let erreur)?: return (erreur as NSError).code
            case nil: return -1
            }
        } catch {
            return (error as NSError).code
        }
    }

    private static func finir() async {
        let activites = Activity<AttributsSuivi>.activities
        for activite in activites {
            await activite.end(nil, dismissalPolicy: .immediate)
        }
        var fichier = "absent"
        if let url = cheminJeton, FileManager.default.fileExists(atPath: url.path) {
            fichier = (try? FileManager.default.removeItem(at: url)) != nil ? "efface" : "echec"
        }
        var suivi = "absent"
        do {
            let base = CKContainer(identifier: CloudSchema.container).privateCloudDatabase
            let (_, resultats) = try await base.modifyRecords(saving: [], deleting: [idSuivi])
            switch resultats[idSuivi] {
            case .success?: suivi = "efface"
            case .failure(let erreur)?:
                suivi = (erreur as? CKError)?.code == .unknownItem ? "absent" : "echec-\((erreur as NSError).code)"
            case nil: suivi = "absent"
            }
        } catch {
            suivi = (error as? CKError)?.code == .zoneNotFound ? "absent" : "echec-\((error as NSError).code)"
        }
        Journal.partage.ecrire("activite-temoin", "fin activites=\(activites.count) fichier=\(fichier) suivi=\(suivi)")
    }
}
