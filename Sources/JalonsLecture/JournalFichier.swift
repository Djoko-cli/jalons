import Foundation

/// Le journal d'un processus : une ligne `<heure locale ISO 8601, millisecondes> | <événement> | <détails>`.
public final class JournalFichier: @unchecked Sendable {
    public static let tailleMax = 1_000_000

    public init(dossier: URL?, nom: String, horloge: @escaping @Sendable () -> Date = { Date() }, fuseau: TimeZone = .current) {}

    public func ecrire(_ evenement: String, _ details: String) {}

    /// `Library/` du conteneur du groupe, ou celui de l'app sans groupe.
    public static func dossierDuGroupe(_ groupe: String) -> URL? { nil }
}
