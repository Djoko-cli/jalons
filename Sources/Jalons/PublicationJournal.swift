import Foundation

/// Le journal de la publication (stub du commit des tests).
final class PublicationJournal: @unchecked Sendable {
    init(url: URL, limit: Int = 1_000_000) {}

    func write(_ event: String, _ details: String) {}

    static let standard = PublicationJournal(
        url: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Jalons/publication.log"))
}
