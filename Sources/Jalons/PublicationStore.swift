import Foundation
import JalonsCore
import JalonsSnapshot

/// Pourquoi une écriture ou une lecture de la zone iCloud a échoué. Le magasin CloudKit (Tâche 5) traduit les `CKError`
/// en ces cas ; l'éditeur ne connaît pas CloudKit.
enum StoreFailure: Error, Equatable {
    /// La zone n'existe pas (ou plus) : l'éditeur la prépare de nouveau.
    case zoneMissing
    /// Djoko a effacé les données de Jalons dans les réglages iCloud : rien n'est recréé.
    case zoneDeletedByUser
    case noAccount
    /// La requête dépasse la limite du serveur : l'éditeur la coupe en deux.
    case requestTooLarge
    /// `code` est le code `CKError` de l'échec, pour le journal ; nil quand l'échec n'en a pas.
    case transient(retryAfter: Double?, code: Int? = nil)
    /// Le texte est un code d'erreur, jamais un titre, une question ni un chemin.
    case permanent(String)
}

/// Un enregistrement lu dans la zone, de n'importe quel Mac.
struct StoredRecord: Sendable, Equatable {
    var name: String
    var kind: RecordKind?
    var mac: String?
    var publishedAt: Date?
    var createdAt: Date?
    var format: Int?
    var instantane: Data?
}

/// Ce que la lecture de l'enregistrement `suivi` rend : rien, un enregistrement qui ne passe pas la validation, ou la demande.
enum LectureSuivi: Sendable, Equatable {
    case absente
    case illisible
    case lue(DemandeSuivi)
}

/// La lecture de la demande d'Activité par le Mac. `absente` : enregistrement ou zone inexistants ; une erreur levée
/// (réseau, compte) ne dit rien de la demande.
protocol LecteurSuivi: Sendable {
    func lireSuivi() async throws -> LectureSuivi
}

/// La zone iCloud de Jalons, vue par l'éditeur. Un faux la remplace dans les tests.
protocol PublicationStore: LecteurSuivi {
    /// Compte disponible et zone créée au besoin.
    func prepare() async throws
    /// Toute la zone, de tous les Mac.
    func fetchAll() async throws -> [StoredRecord]
    /// Écrit et efface, un résultat par enregistrement. `publishedAt` est l'heure de publication des feuilles écrites.
    func apply(saves: [DesiredRecord], deletes: [String], mac: String,
               publishedAt: Date) async throws -> [String: Result<Void, StoreFailure>]
}
