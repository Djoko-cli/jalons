import Foundation

/// Le verrou de la publication : un seul processus Jalons publie par compte macOS.
final class PublicationLock {
    /// `~/Library/Application Support/Jalons/publication.verrou`.
    static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Jalons/publication.verrou")
    }

    static func acquire(at url: URL) -> PublicationLock? {
        nil
    }
}
