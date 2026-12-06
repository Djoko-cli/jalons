import Foundation

/// Journal de l'app : une ligne `<heure locale ISO 8601, millisecondes> | <événement> | <détails>`, écrite dans
/// `Library/jalons.log` du conteneur du groupe d'apps (ou de l'app quand le groupe manque), lu depuis le Mac.
/// En mode `-fixture`, toujours dans `Library/` de l'app : `captures.sh` le lit là.
///
/// Les événements : `lancement`, `cache`, `lecture`, `echec`, `abonnement`, `push-enregistre`, `push-echec`, `reveil`,
/// `premier-plan` et `rendu`. Les détails sont des comptes, des durées, des noms d'enregistrements et des codes en
/// `clé=valeur` : jamais un titre, une question, un chemin, un nom d'appareil ni le texte d'une erreur.
final class Journal: @unchecked Sendable {
    static let partage = Journal()
    static let groupe = "group.io.github.djoko-cli.jalons"
    static let tailleMax = 1_000_000

    private let verrou = NSLock()
    private let format: DateFormatter
    private let url: URL?

    private init() {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSXXXXX"
        format = f
        let gestionnaire = FileManager.default
        let appLibrary = gestionnaire.urls(for: .libraryDirectory, in: .userDomainMask).first
        let enFixture = ProcessInfo.processInfo.arguments.contains("-fixture")
        let dossier: URL?
        if enFixture {
            dossier = appLibrary
        } else {
            dossier = gestionnaire.containerURL(forSecurityApplicationGroupIdentifier: Journal.groupe)?
                .appendingPathComponent("Library", isDirectory: true) ?? appLibrary
        }
        if let dossier {
            try? gestionnaire.createDirectory(at: dossier, withIntermediateDirectories: true)
            url = dossier.appendingPathComponent("jalons.log")
        } else {
            url = nil
        }
    }

    func ecrire(_ evenement: String, _ details: String) {
        let propre = details.replacingOccurrences(of: "\n", with: " ")
        verrou.lock()
        defer { verrou.unlock() }
        guard let url, let donnees = "\(format.string(from: Date())) | \(evenement) | \(propre)\n".data(using: .utf8) else { return }
        faireTourner(url)
        if let poignee = try? FileHandle(forWritingTo: url) {
            poignee.seekToEndOfFile()
            poignee.write(donnees)
            try? poignee.close()
        } else {
            try? donnees.write(to: url)
        }
    }

    /// Au-delà de `tailleMax` octets, le journal passe à `jalons.log.1` (le précédent `.1` est remplacé).
    private func faireTourner(_ url: URL) {
        let gestionnaire = FileManager.default
        guard let taille = (try? gestionnaire.attributesOfItem(atPath: url.path))?[.size] as? Int, taille > Journal.tailleMax else { return }
        let ancien = url.appendingPathExtension("1")
        try? gestionnaire.removeItem(at: ancien)
        try? gestionnaire.moveItem(at: url, to: ancien)
    }
}
