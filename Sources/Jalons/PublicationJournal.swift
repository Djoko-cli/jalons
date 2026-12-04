import Foundation

/// Le journal de la publication : une ligne par événement, `<heure locale ISO 8601, ms> | <événement> | <détails>`.
/// Il porte des comptes, des durées, des noms d'enregistrements et des codes d'erreur, jamais un titre, une question
/// ni un chemin. Au-delà de `limit` octets, le fichier passe à `<nom>.1` (une seule génération gardée).
/// Écrire ne lève jamais : un journal qui échoue ne doit pas arrêter la publication.
final class PublicationJournal: @unchecked Sendable {
    private let url: URL
    private let limit: Int
    private let lock = NSLock()

    init(url: URL, limit: Int = 1_000_000) {
        self.url = url
        self.limit = limit
    }

    /// `~/Library/Logs/Jalons/publication.log`.
    static let standard = PublicationJournal(
        url: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Jalons/publication.log"))

    func write(_ event: String, _ details: String) {
        lock.withLock {
            let line = "\(Self.stamp(Date())) | \(event) | \(details)\n"
            let data = Data(line.utf8)
            let fileManager = FileManager.default
            do {
                try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                let size = (try? fileManager.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
                if size > 0, size + data.count > limit {
                    let previous = URL(fileURLWithPath: url.path + ".1")
                    try? fileManager.removeItem(at: previous)
                    try fileManager.moveItem(at: url, to: previous)
                }
                if !fileManager.fileExists(atPath: url.path) {
                    fileManager.createFile(atPath: url.path, contents: nil)
                }
                let handle = try FileHandle(forWritingTo: url)
                defer { try? handle.close() }
                try handle.seekToEnd()
                try handle.write(contentsOf: data)
            } catch {
                // Rien à faire : le journal est un témoin, pas une dépendance.
            }
        }
    }

    private static func stamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSXXXXX"
        return formatter.string(from: date)
    }
}
