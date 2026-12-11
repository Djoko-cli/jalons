import CloudKit
import Foundation
import JalonsSnapshot

/// La zone iCloud de Jalons, lue par CloudKit (base privée), en lecture seule : seul l'abonnement s'écrit.
/// Tout texte d'erreur a la forme `clé=valeur` du filtre du journal (`TexteSource`) : un code, jamais un message.
public final class CloudKitSourceZone: SourceZone, Sendable {
    public static let abonnementID = "jalons-zone"
    /// L'ancien abonnement, retiré au premier lancement de l'app des alertes.
    public static let abonnementAttentesID = "jalons-attentes"
    public static let abonnementAlertesID = "jalons-alertes"
    private static let zoneID = CKRecordZone.ID(zoneName: CloudSchema.zone, ownerName: CKCurrentUserDefaultName)

    private let base: CKDatabase

    /// Crée le `CKContainer` : seulement en marche normale, jamais dans un test ni en mode `-fixture`.
    public init() {
        base = CKContainer(identifier: CloudSchema.container).privateCloudDatabase
    }

    // MARK: - SourceZone

    public func changements(depuis jeton: Data?) async throws -> PageZone {
        do {
            let depuis = try Self.jeton(jeton)
            let page = try await base.recordZoneChanges(inZoneWith: Self.zoneID, since: depuis)
            var modifies: [EnregistrementZone] = []
            var ignores = 0
            for resultat in page.modificationResultsByID.values {
                switch resultat {
                case .success(let modification):
                    if let enregistrement = Self.enregistrement(modification.record) {
                        modifies.append(enregistrement)
                    } else {
                        ignores += 1
                    }
                case .failure:
                    // Le jeton n'avance pas : le changement n'est pas perdu.
                    throw ErreurLecture.passagere("enregistrement=echec")
                }
            }
            guard let donnees = Self.donnees(page.changeToken) else {
                throw ErreurLecture.definitive("jeton=non_archivable")
            }
            return PageZone(modifies: modifies, supprimes: page.deletions.map { $0.recordID.recordName },
                            ignores: ignores, jeton: donnees, encore: page.moreComing)
        } catch let erreur as ErreurLecture {
            throw erreur
        } catch {
            throw Self.erreur(error)
        }
    }

    public func abonner() async throws -> String {
        let base = self.base
        return try await Self.abonner(
            sauver: { try await base.modifySubscriptions(saving: [Self.abonnement()], deleting: []).saveResults },
            lister: { try await base.allSubscriptions() })
    }

    /// L'abonnement aux alertes : enregistré puis relu, comme celui de la zone.
    public func abonnerAlertes() async throws -> String {
        let base = self.base
        return try await Self.abonnerAuxAlertes(
            sauver: { try await base.modifySubscriptions(saving: [$0], deleting: []).saveResults },
            lister: { try await base.allSubscriptions() })
    }

    /// Le retrait de l'abonnement aux alertes ; un abonnement déjà absent est un retrait réussi.
    public func desabonnerAlertes() async throws -> String {
        let base = self.base
        return try await Self.desabonnerDesAlertes(
            retirer: { try await base.modifySubscriptions(saving: [], deleting: [$0]).deleteResults })
    }

    /// Le retrait de l'ancien abonnement aux attentes ; un abonnement déjà absent est un retrait réussi.
    public func desabonnerAttentes() async throws -> String {
        let base = self.base
        return try await Self.retirerHeritage(
            retirer: { try await base.modifySubscriptions(saving: [], deleting: [$0]).deleteResults })
    }

    // Le câblage des trois gestes : chacun nomme l'abonnement qu'il vise et le donne à la fermeture qui parle à CloudKit,
    // de sorte qu'un test le lit sans CKContainer.

    /// « Abonner aux alertes » vise `jalons-alertes` : la fermeture reçoit l'abonnement à enregistrer.
    static func abonnerAuxAlertes(sauver: (CKSubscription) async throws -> [CKSubscription.ID: Result<CKSubscription, any Error>],
                                  lister: () async throws -> [CKSubscription]) async throws -> String {
        let abonnement = Self.abonnementAlertes()
        return try await abonner(sauver: { try await sauver(abonnement) }, lister: lister, pour: abonnement.subscriptionID)
    }

    /// « Désabonner des alertes » vise `jalons-alertes` : la fermeture reçoit l'identifiant à retirer.
    static func desabonnerDesAlertes(retirer: (CKSubscription.ID) async throws -> [CKSubscription.ID: Result<Void, any Error>]) async throws -> String {
        let id = Self.abonnementAlertesID
        return try await desabonner(pour: id, retirer: { try await retirer(id) })
    }

    /// « Retirer l'héritage » vise `jalons-attentes` : la fermeture reçoit l'identifiant à retirer.
    static func retirerHeritage(retirer: (CKSubscription.ID) async throws -> [CKSubscription.ID: Result<Void, any Error>]) async throws -> String {
        let id = Self.abonnementAttentesID
        return try await desabonner(pour: id, retirer: { try await retirer(id) })
    }

    /// L'enregistrement est jugé avant la liste : un refus (conteneur de Production) est dit tel quel, jamais masqué par
    /// l'échec d'une liste qu'on n'appelle pas.
    static func abonner(sauver: () async throws -> [CKSubscription.ID: Result<CKSubscription, any Error>],
                        lister: () async throws -> [CKSubscription], pour id: CKSubscription.ID = abonnementID) async throws -> String {
        do {
            let resultats = try await sauver()
            guard let resultat = resultats[id] else { throw ErreurLecture.definitive("abonnement=sans_reponse") }
            if case .failure(let error) = resultat { throw erreur(error) }
            let abonnements = try await lister()
            return try compteRendu(pour: id, saveResults: resultats, abonnements: abonnements)
        } catch let erreur as ErreurLecture {
            throw erreur
        } catch {
            throw Self.erreur(error)
        }
    }

    /// `unknownItem` (code 11), par élément ou dans l'échec partiel, est un retrait réussi : l'abonnement n'existait plus.
    static func desabonner(pour id: CKSubscription.ID, retirer: () async throws -> [CKSubscription.ID: Result<Void, any Error>]) async throws -> String {
        do {
            let resultats = try await retirer()
            guard let resultat = resultats[id] else { throw ErreurLecture.definitive("abonnement=sans_reponse") }
            switch resultat {
            case .success: return "abonnement=\(id) etat=retire"
            case .failure(let error):
                if (error as? CKError)?.code == .unknownItem { return "abonnement=\(id) etat=absent" }
                throw erreur(error)
            }
        } catch let erreur as ErreurLecture {
            throw erreur
        } catch let ck as CKError where ck.code == .partialFailure {
            let parElement = ck.partialErrorsByItemID ?? [:]
            let absent = (parElement[id] as? CKError)?.code == .unknownItem
            if absent && parElement.count == 1 { return "abonnement=\(id) etat=absent" }
            throw Self.erreur(ck)
        } catch {
            throw Self.erreur(error)
        }
    }

    // MARK: - Enregistrements

    /// Les champs du schéma déployé (`CloudSchema`), ni plus ni moins : un champ absent ou d'un autre type donne nil.
    public static func enregistrement(_ record: CKRecord) -> EnregistrementZone? {
        let nom = record.recordID.recordName
        switch record.recordType {
        case CloudSchema.Feuille.type:
            guard let format = entier(record[CloudSchema.Feuille.format]) else { return nil }
            guard let instantane = record[CloudSchema.Feuille.instantane] as? Data else { return nil }
            guard let mac = record[CloudSchema.Feuille.mac] as? String else { return nil }
            guard let publieLe = record[CloudSchema.Feuille.publieLe] as? Date else { return nil }
            return .feuille(FeuilleLue(nom: nom, format: format, instantane: instantane, mac: mac, publieLe: publieLe))
        case CloudSchema.Attente.type:
            guard let feuille = record[CloudSchema.Attente.feuille] as? String else { return nil }
            guard let titreFeuille = record[CloudSchema.Attente.titreFeuille] as? String else { return nil }
            guard let question = record[CloudSchema.Attente.question] as? String else { return nil }
            guard let depuis = record[CloudSchema.Attente.depuis] as? Date else { return nil }
            guard let mac = record[CloudSchema.Attente.mac] as? String else { return nil }
            return .attente(AttenteLue(nom: nom, feuille: feuille, titreFeuille: titreFeuille, question: question,
                                       depuis: depuis, mac: mac))
        case CloudSchema.Alerte.type:
            // Seule la présence compte (le retrait de la notification) : les champs se lisent dans la charge de la notification.
            return .alerte(AlerteLue(nom: nom))
        default:
            return nil
        }
    }

    /// `format` : `Int64` côté CloudKit, `Int` accepté aussi ; tout autre type est refusé.
    private static func entier(_ valeur: (any CKRecordValue)?) -> Int? {
        if let n = valeur as? Int64 { return Int(n) }
        return valeur as? Int
    }

    // MARK: - Erreurs

    public static func erreur(_ error: any Error) -> ErreurLecture {
        if let deja = error as? ErreurLecture { return deja }
        guard let ck = error as? CKError else { return .definitive("type=" + nomDuType(error)) }
        switch ck.code {
        case .changeTokenExpired:
            return .jetonPerime
        case .zoneNotFound, .userDeletedZone:
            return .zoneAbsente
        case .notAuthenticated:
            return .compteAbsent
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy,
             .accountTemporarilyUnavailable:
            return .passagere(texte(ck))
        case .partialFailure:
            let parElement = ck.partialErrorsByItemID ?? [:]
            let toutesAbsentes = !parElement.isEmpty && parElement.values.allSatisfy {
                let code = ($0 as? CKError)?.code
                return code == .zoneNotFound || code == .userDeletedZone
            }
            return toutesAbsentes ? .zoneAbsente : .passagere(texte(ck))
        default:
            return .definitive(texte(ck))
        }
    }

    /// `ck=<code>`, plus `refus=production` quand le serveur refuse l'abonnement d'un conteneur de Production.
    /// Le message du serveur lui-même n'entre jamais dans le texte.
    private static func texte(_ ck: CKError) -> String {
        var texte = "ck=\(ck.code.rawValue)"
        if refusDeProduction(ck) { texte += " refus=production" }
        return texte
    }

    private static func refusDeProduction(_ ck: CKError) -> Bool {
        let motif = "production container"
        var messages = [ck.localizedDescription]
        messages += ck.userInfo.values.compactMap { $0 as? String }
        return messages.contains { $0.lowercased().contains(motif) }
    }

    private static func nomDuType(_ error: any Error) -> String {
        let nom = reduire(String(describing: type(of: error)), permis: { $0 == 46 }, maximum: 48)
        return nom.isEmpty ? "inconnu" : nom
    }

    /// Ne garde que les lettres ASCII, les chiffres, `_` et les octets de `permis`, `maximum` au plus.
    private static func reduire(_ texte: String, permis: (UInt8) -> Bool, maximum: Int) -> String {
        let gardes = texte.utf8.filter {
            ($0 >= 97 && $0 <= 122) || ($0 >= 65 && $0 <= 90) || ($0 >= 48 && $0 <= 57) || $0 == 95 || permis($0)
        }
        return String(decoding: gardes.prefix(maximum), as: UTF8.self)
    }

    // MARK: - Abonnement

    /// Un abonnement silencieux à la zone : `content-available` seul, ni titre, ni texte, ni son.
    public static func abonnement() -> CKRecordZoneSubscription {
        let abonnement = CKRecordZoneSubscription(zoneID: zoneID, subscriptionID: abonnementID)
        let info = CKSubscription.NotificationInfo()
        info.shouldSendContentAvailable = true
        abonnement.notificationInfo = info
        return abonnement
    }

    /// L'abonnement aux alertes (I2) : une notification visible (texte localisé, son) à chaque `Alerte` créée, jamais à sa
    /// modification ; `mutable-content` laisse l'extension remplacer le texte et poser le niveau, et `desiredKeys` lui
    /// donne les champs sans relire iCloud.
    public static func abonnementAlertes() -> CKQuerySubscription {
        let abonnement = CKQuerySubscription(recordType: CloudSchema.Alerte.type, predicate: NSPredicate(value: true),
                                             subscriptionID: abonnementAlertesID, options: [.firesOnRecordCreation])
        abonnement.zoneID = zoneID
        let info = CKSubscription.NotificationInfo()
        info.alertLocalizationKey = TexteNotification.cleAlerte
        info.alertLocalizationArgs = [CloudSchema.Alerte.titreFeuille, CloudSchema.Alerte.question]
        info.soundName = "default"
        info.desiredKeys = [CloudSchema.Alerte.niveau, CloudSchema.Alerte.nombre, CloudSchema.Alerte.feuille,
                            CloudSchema.Alerte.titreFeuille, CloudSchema.Alerte.question]
        info.shouldSendMutableContent = true
        info.shouldSendContentAvailable = true
        abonnement.notificationInfo = info
        return abonnement
    }

    /// Le compte rendu de l'enregistrement de l'abonnement de la zone, pour le journal.
    public static func compteRendu(saveResults: [CKSubscription.ID: Result<CKSubscription, any Error>],
                                   abonnements: [CKSubscription]) throws -> String {
        try compteRendu(pour: abonnementID, saveResults: saveResults, abonnements: abonnements)
    }

    /// Le compte rendu de l'enregistrement de l'abonnement `id`, pour le journal : identifiants et types seulement.
    public static func compteRendu(pour id: CKSubscription.ID, saveResults: [CKSubscription.ID: Result<CKSubscription, any Error>],
                                   abonnements: [CKSubscription]) throws -> String {
        guard let resultat = saveResults[id] else { throw ErreurLecture.definitive("abonnement=sans_reponse") }
        if case .failure(let error) = resultat { throw erreur(error) }
        var mots = ["abonnement=\(id)", "etat=enregistre", "total=\(abonnements.count)"]
        for sub in abonnements.prefix(5) {
            let identifiant = reduire(sub.subscriptionID, permis: { $0 == 46 || $0 == 58 || $0 == 45 }, maximum: 40)
            mots.append("sub=\(identifiant.isEmpty ? "inconnu" : identifiant):\(genre(sub))")
        }
        return mots.joined(separator: " ")
    }

    private static func genre(_ sub: CKSubscription) -> String {
        switch sub {
        case is CKRecordZoneSubscription: return "zone"
        case is CKQuerySubscription: return "requete"
        case is CKDatabaseSubscription: return "base"
        default: return "autre"
        }
    }

    // MARK: - Jeton

    /// nil pour nil ; des données illisibles sont un jeton périmé (le modèle relit alors depuis nil).
    public static func jeton(_ donnees: Data?) throws -> CKServerChangeToken? {
        guard let donnees else { return nil }
        do {
            guard let jeton = try NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: donnees) else {
                throw ErreurLecture.jetonPerime
            }
            return jeton
        } catch {
            throw ErreurLecture.jetonPerime
        }
    }

    public static func donnees(_ jeton: CKServerChangeToken) -> Data? {
        try? NSKeyedArchiver.archivedData(withRootObject: jeton, requiringSecureCoding: true)
    }
}

// MARK: - DepotZone

extension CloudKitSourceZone: DepotZone {
    private static var idSuivi: CKRecord.ID { CKRecord.ID(recordName: CloudSchema.Suivi.nom, zoneID: zoneID) }

    /// L'enregistrement `suivi` aux sept champs du schéma, ni plus ni moins.
    public static func enregistrementSuivi(_ demande: DemandeSuivi) -> CKRecord {
        let enregistrement = CKRecord(recordType: CloudSchema.Suivi.type, recordID: idSuivi)
        enregistrement[CloudSchema.Suivi.jeton] = demande.jeton as NSString
        enregistrement[CloudSchema.Suivi.feuille] = demande.feuille as NSString
        enregistrement[CloudSchema.Suivi.mac] = demande.mac as NSString
        enregistrement[CloudSchema.Suivi.plan] = demande.plan as NSString
        enregistrement[CloudSchema.Suivi.debut] = demande.debut as NSDate
        enregistrement[CloudSchema.Suivi.environnement] = demande.environnement.rawValue as NSString
        enregistrement[CloudSchema.Suivi.activite] = demande.activite as NSString
        return enregistrement
    }

    /// Une écriture de tous les champs : idempotente. Une erreur se réduit à son code (`erreur`), jamais au texte qui
    /// pourrait citer le jeton.
    public func deposerSuivi(_ demande: DemandeSuivi) async throws {
        do {
            let resultat = try await base.modifyRecords(saving: [Self.enregistrementSuivi(demande)], deleting: [],
                                                        savePolicy: .allKeys)
            guard let sauvegarde = resultat.saveResults[Self.idSuivi] else { throw ErreurLecture.definitive("depot=sans_reponse") }
            if case .failure(let erreur) = sauvegarde { throw Self.erreur(erreur) }
        } catch let erreur as ErreurLecture {
            throw erreur
        } catch {
            throw Self.erreur(error)
        }
    }

    /// Une demande déjà absente (`unknownItem`) est un retrait réussi.
    public func retirerSuivi() async throws {
        do {
            let resultat = try await base.modifyRecords(saving: [], deleting: [Self.idSuivi])
            guard let retrait = resultat.deleteResults[Self.idSuivi] else { throw ErreurLecture.definitive("depot=sans_reponse") }
            if case .failure(let erreur) = retrait, (erreur as? CKError)?.code != .unknownItem { throw Self.erreur(erreur) }
        } catch let erreur as ErreurLecture {
            throw erreur
        } catch let ck as CKError where ck.code == .unknownItem {
            return
        } catch {
            throw Self.erreur(error)
        }
    }
}
