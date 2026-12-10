import Darwin
import Foundation

/// Le verrou de la publication : un seul processus Jalons publie par compte macOS.
///
/// `flock` seulement, jamais `lockf` ni `fcntl` : ceux-ci laissent un même processus prendre le verrou deux fois. Le
/// descripteur reste ouvert tant que l'objet vit ; l'éditeur garde l'objet toute sa vie.
final class PublicationLock {
    private let descriptor: Int32

    private init(descriptor: Int32) {
        self.descriptor = descriptor
    }

    deinit {
        close(descriptor)
    }

    /// `~/Library/Application Support/Jalons/publication.verrou`.
    static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Jalons/publication.verrou")
    }

    /// Pourquoi le verrou n'a pas été pris : tenu par un autre descripteur, ou fichier impossible à ouvrir.
    enum Refus: Error, Equatable { case tenu, inaccessible }

    /// Comme `acquire`, mais dit pourquoi le verrou manque.
    static func essayer(at url: URL) -> Result<PublicationLock, Refus> {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let descriptor = open(url.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { return .failure(.inaccessible) }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            let tenu = errno == EWOULDBLOCK
            close(descriptor)
            return .failure(tenu ? .tenu : .inaccessible)
        }
        return .success(PublicationLock(descriptor: descriptor))
    }

    /// Crée le dossier, ouvre le fichier et pose le verrou ; nil si un autre descripteur le tient, même dans ce processus.
    static func acquire(at url: URL) -> PublicationLock? {
        try? essayer(at: url).get()
    }
}
