import Foundation
import Testing
@testable import JalonsLecture

@Suite struct JournalFichierTests {
    func avecDossier(_ corps: (URL) throws -> Void) throws {
        let dossier = FileManager.default.temporaryDirectory.appendingPathComponent("jalons-journal-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dossier) }
        try corps(dossier)
    }

    static let instant = Temoin.date(12, 4, 16, 5)

    func lignes(_ url: URL) throws -> [String] {
        try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
    }

    @Test func eachProcessWritesItsOwnJournal() throws {
        try avecDossier { dossier in
            // Le dossier est créé au besoin, et deux processus (deux noms) ne partagent aucun fichier.
            let sous = dossier.appendingPathComponent("Library")
            let app = JournalFichier(dossier: sous, nom: "jalons.log", horloge: { Self.instant }, fuseau: Temoin.fuseau)
            let extensionNotif = JournalFichier(dossier: sous, nom: "notifications.log", horloge: { Self.instant }, fuseau: Temoin.fuseau)
            app.ecrire("lecture", "pages=1 modifies=2")
            extensionNotif.ecrire("recu", "cles=3\nsuite")
            app.ecrire("rendu", "change=oui")
            // La forme de ligne, l'heure locale du fuseau donné, millisecondes comprises, et un seul saut de ligne par ligne.
            #expect(try lignes(sous.appendingPathComponent("jalons.log"))
                    == ["2026-12-04T16:05:00.000+09:00 | lecture | pages=1 modifies=2",
                        "2026-12-04T16:05:00.000+09:00 | rendu | change=oui"])
            #expect(try lignes(sous.appendingPathComponent("notifications.log"))
                    == ["2026-12-04T16:05:00.000+09:00 | recu | cles=3 suite"])
            let presents = try FileManager.default.contentsOfDirectory(atPath: sous.path).sorted()
            #expect(presents == ["jalons.log", "notifications.log"])
        }
    }

    @Test func aJournalPastItsSizeTurnsOver() throws {
        try avecDossier { dossier in
            let journal = JournalFichier(dossier: dossier, nom: "jalons.log", horloge: { Self.instant }, fuseau: Temoin.fuseau)
            // Quatre lignes de 300 000 octets passent le plafond (1 200 000) : la cinquième écriture fait tourner le journal.
            for i in 1...5 { journal.ecrire("bloc", "n\(i) " + String(repeating: "x", count: 300_000)) }
            let courant = try lignes(dossier.appendingPathComponent("jalons.log"))
            let ancien = try lignes(dossier.appendingPathComponent("jalons.log.1"))
            #expect(courant.count == 1)
            #expect(courant.first?.contains("| bloc | n5 ") == true)
            #expect(ancien.count == 4)
            #expect(ancien.first?.contains("| bloc | n1 ") == true)
            #expect(ancien.last?.contains("| bloc | n4 ") == true)
        }
    }

    @Test func aJournalWithoutAFolderWritesNothingAndDoesNotCrash() {
        JournalFichier(dossier: nil, nom: "jalons.log").ecrire("lecture", "pages=1")
    }
}
