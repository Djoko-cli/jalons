import CloudKit
import Foundation
import JalonsSnapshot

/// La zone iCloud de Jalons, lue par CloudKit (base privée), en lecture seule : seul l'abonnement s'écrit.
/// Tout texte d'erreur a la forme `clé=valeur` du filtre du journal (`TexteSource`) : un code, jamais un message.
public final class CloudKitSourceZone: SourceZone, Sendable {
    public static let abonnementID = "jalons-zone"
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

    /// L'enregistrement est jugé avant la liste : un refus (conteneur de Production) est dit tel quel, jamais masqué par
    /// l'échec d'une liste qu'on n'appelle pas.
    static func abonner(sauver: () async throws -> [CKSubscription.ID: Result<CKSubscription, any Error>],
                        lister: () async throws -> [CKSubscription]) async throws -> String {
        do {
            let resultats = try await sauver()
            guard let resultat = resultats[abonnementID] else { throw ErreurLecture.definitive("abonnement=sans_reponse") }
            if case .failure(let error) = resultat { throw erreur(error) }
            let abonnements = try await lister()
            return try compteRendu(saveResults: resultats, abonnements: abonnements)
        } catch let erreur as ErreurLecture {
            throw erreur
        } catch {
            throw Self.erreur(error)
        }
    }

    public func abonnerAttentes() async throws -> String { throw ErreurLecture.definitive("non-implemente") }
    public func desabonnerAttentes() async throws -> String { throw ErreurLecture.definitive("non-implemente") }

    static func abonner(sauver: () async throws -> [CKSubscription.ID: Result<CKSubscription, any Error>],
                        lister: () async throws -> [CKSubscription], pour id: CKSubscription.ID) async throws -> String {
        throw ErreurLecture.definitive("non-implemente")
    }

    static func desabonner(retirer: () async throws -> [CKSubscription.ID: Result<CKSubscription.ID, any Error>]) async throws -> String {
        throw ErreurLecture.definitive("non-implemente")
    }

    public static let abonnementAttentesID = "jalons-attentes"

    public static func abonnementAttentes() -> CKQuerySubscription {
        CKQuerySubscription(recordType: "Vide", predicate: NSPredicate(value: false), options: [.firesOnRecordDeletion])
    }

    public static func compteRendu(pour id: CKSubscription.ID, saveResults: [CKSubscription.ID: Result<CKSubscription, any Error>],
                                   abonnements: [CKSubscription]) throws -> String {
        throw ErreurLecture.definitive("non-implemente")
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

    /// Le compte rendu de l'enregistrement de l'abonnement, pour le journal : identifiants et types seulement.
    public static func compteRendu(saveResults: [CKSubscription.ID: Result<CKSubscription, any Error>],
                                   abonnements: [CKSubscription]) throws -> String {
        guard let resultat = saveResults[abonnementID] else { throw ErreurLecture.definitive("abonnement=sans_reponse") }
        if case .failure(let error) = resultat { throw erreur(error) }
        var mots = ["abonnement=\(abonnementID)", "etat=enregistre", "total=\(abonnements.count)"]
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
