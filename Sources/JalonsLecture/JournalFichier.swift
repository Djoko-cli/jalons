import Foundation

/// Le journal d'un processus : une ligne `<heure locale ISO 8601, millisecondes> | <événement> | <détails>`, écrite dans
/// `<dossier>/<nom>`. Chaque processus (l'app, l'extension de notification, le widget) a son nom de fichier : aucun
/// fichier n'a deux écrivains. Au-delà de `tailleMax` octets, le journal passe à `<nom>.1` (le précédent `.1` est remplacé).
///
/// Les détails sont des comptes, des durées, des noms d'enregistrements et des codes en `clé=valeur` : jamais un titre,
/// une question, un chemin, un nom d'appareil ni le texte d'une erreur. Le verrou ne protège que les écritures des
/// threads du processus ; il n'y a aucun verrou de fichier.
public final class JournalFichier: @unchecked Sendable {
    public static let tailleMax = 1_000_000

    private let verrou = NSLock()
    private let format: DateFormatter
    private let horloge: @Sendable () -> Date
    private let url: URL?

    public init(dossier: URL?, nom: String, horloge: @escaping @Sendable () -> Date = { Date() }, fuseau: TimeZone = .current) {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = fuseau
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSXXXXX"
        format = f
        self.horloge = horloge
        if let dossier {
            try? FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
            url = dossier.appendingPathComponent(nom)
        } else {
            url = nil
        }
    }

    public func ecrire(_ evenement: String, _ details: String) {
        let propre = details.replacingOccurrences(of: "\n", with: " ")
        verrou.lock()
        defer { verrou.unlock() }
        guard let url, let donnees = "\(format.string(from: horloge())) | \(evenement) | \(propre)\n".data(using: .utf8) else { return }
        faireTourner(url)
        if let poignee = try? FileHandle(forWritingTo: url) {
            // `seekToEndOfFile()` et `write(_:)` lèvent une exception Objective-C (disque plein) que Swift ne rattrape pas :
            // les versions `throws` évitent de faire tomber les trois processus.
            try? poignee.seekToEnd()
            try? poignee.write(contentsOf: donnees)
            try? poignee.close()
        } else {
            try? donnees.write(to: url)
        }
    }

    private func faireTourner(_ url: URL) {
        let gestionnaire = FileManager.default
        guard let taille = (try? gestionnaire.attributesOfItem(atPath: url.path))?[.size] as? Int, taille > JournalFichier.tailleMax else { return }
        let ancien = url.appendingPathExtension("1")
        try? gestionnaire.removeItem(at: ancien)
        try? gestionnaire.moveItem(at: url, to: ancien)
    }

    /// `Library/` du conteneur du groupe, ou celui de l'app sans groupe.
    public static func dossierDuGroupe(_ groupe: String) -> URL? {
        let gestionnaire = FileManager.default
        if let conteneur = gestionnaire.containerURL(forSecurityApplicationGroupIdentifier: groupe) {
            return conteneur.appendingPathComponent("Library", isDirectory: true)
        }
        return gestionnaire.urls(for: .libraryDirectory, in: .userDomainMask).first
    }
}
