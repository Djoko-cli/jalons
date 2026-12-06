import CloudKit
import Foundation
import JalonsLecture

/// Témoin de la Tâche 1 du plan de la phase 5, remplacé par `JournalFichier` (JalonsLecture) à la Tâche 3 : le journal
/// d'une extension, dans `Library/` du conteneur du groupe d'apps, à la forme de ligne du journal de l'app. Il porte
/// aussi la lecture bornée de la zone que l'extension de notification et le widget essaient sur l'iPhone.
final class JournalTemoin: @unchecked Sendable {
    static let groupe = "group.io.github.djoko-cli.jalons"

    private let verrou = NSLock()
    private let format: DateFormatter
    private let url: URL?

    init(nom: String) {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSXXXXX"
        format = f
        if let dossier = JournalTemoin.dossier() {
            try? FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
            url = dossier.appendingPathComponent(nom)
        } else {
            url = nil
        }
    }

    static func dossier() -> URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupe)?
            .appendingPathComponent("Library", isDirectory: true)
    }

    func ecrire(_ evenement: String, _ details: String) {
        let propre = details.replacingOccurrences(of: "\n", with: " ")
        verrou.lock()
        defer { verrou.unlock() }
        guard let url, let donnees = "\(format.string(from: Date())) | \(evenement) | \(propre)\n".data(using: .utf8) else { return }
        if let poignee = try? FileHandle(forWritingTo: url) {
            poignee.seekToEndOfFile()
            poignee.write(donnees)
            try? poignee.close()
        } else {
            try? donnees.write(to: url)
        }
    }

    /// La structure d'une charge : chemins de clés sur trois niveaux et types des valeurs, jamais une valeur.
    static func structure(_ valeur: Any, profondeur: Int = 0) -> String {
        if let dictionnaire = valeur as? [AnyHashable: Any] {
            guard profondeur < 3 else { return "Dict" }
            let parties = dictionnaire.map { (String(describing: $0.key.base), $0.value) }
                .sorted { $0.0 < $1.0 }
                .map { cle, sous in
                    let forme = structure(sous, profondeur: profondeur + 1)
                    return forme.hasPrefix("{") ? cle + forme : cle + ":" + forme
                }
            return "{" + parties.joined(separator: ",") + "}"
        }
        if valeur is String { return "String" }
        if valeur is NSNumber { return "Number" }
        if valeur is [Any] { return "Array" }
        return "Autre"
    }

    /// Une lecture de la zone depuis le jeton du cache de l'app, bornée à `delai` secondes. Le cache n'est pas écrit.
    static func lireLaZone(delai: Double) async -> String {
        let (flux, suite) = AsyncStream.makeStream(of: String.self)
        Task { suite.yield(await lire()) }
        let minuterie = Task {
            try? await Task.sleep(for: .seconds(delai))
            suite.yield("echec erreur=delai secondes=\(Int(delai))")
        }
        defer { minuterie.cancel() }
        for await resultat in flux { return resultat }
        return "echec erreur=flux"
    }

    private static func lire() async -> String {
        let fichier = dossier()?.appendingPathComponent("jalons-zone.json")
        var cache: CacheZone?
        if let fichier, case .success(let lu) = FichierCache.lire(fichier) { cache = lu }
        var jeton = cache?.jeton
        var etat = cache?.etat ?? EtatZone()
        var pages = 0, modifies = 0, supprimes = 0
        let debut = ContinuousClock.now
        do {
            let source = CloudKitSourceZone()
            var encore = true
            while encore {
                let page = try await source.changements(depuis: jeton)
                etat.appliquer(modifies: page.modifies, supprimes: page.supprimes)
                jeton = page.jeton
                pages += 1
                modifies += page.modifies.count
                supprimes += page.supprimes.count
                encore = page.encore
            }
        } catch let erreur as ErreurLecture {
            return "echec erreur=\(nom(erreur))"
        } catch {
            return "echec erreur=inattendue"
        }
        let duree = debut.duration(to: .now).components
        let ms = duree.seconds * 1000 + duree.attoseconds / 1_000_000_000_000_000
        return "lecture ms=\(ms) pages=\(pages) modifies=\(modifies) supprimes=\(supprimes) attentes=\(etat.attentes.count) "
            + "cache=\(cache == nil ? "absent" : "lu")"
    }

    private static func nom(_ erreur: ErreurLecture) -> String {
        switch erreur {
        case .jetonPerime: "jetonPerime"
        case .zoneAbsente: "zoneAbsente"
        case .compteAbsent: "compteAbsent"
        case .passagere(let code): "passagere " + code
        case .definitive(let code): "definitive " + code
        }
    }
}
