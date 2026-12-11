import Foundation
import Testing
@testable import JalonsCore

/// Le compte rendu de mise au point (`attentes.txt`) : des comptes et des raisons, jamais une question, un titre ou un
/// dossier, puisqu'il peut être lu hors de la machine.
@Suite struct SessionsReportTests {
    private func record(_ id: String, archived: Bool = false, status: String?, wait: SessionWaitKind?) -> SessionRecord {
        SessionRecord(id: id, title: "Titre secret", folders: ["/essai/dossier-secret"], isArchived: archived,
                      status: status, wait: wait, since: Date(timeIntervalSince1970: 0), turn: nil)
    }

    @Test func countsByStatusWithoutAnyValue() {
        let snapshot = SessionsSnapshot(records: [
            record("local_a", status: "blocked", wait: .question("Question secrète ?")),
            record("local_b", status: "review_ready", wait: .review),
            record("local_c", status: "completed", wait: nil),
            record("local_d", status: nil, wait: nil),
            record("local_e", archived: true, status: nil, wait: nil),
        ], problem: nil)
        #expect(snapshot.report == """
            fiches lues : 5, dont 1 archivées
            non archivées : vous attend 1 ; à relire 1 ; terminées 1 ; sans résumé 1
            à relire tues : vues 0 ; travail en cours 0
            problème : aucun

            """)
        #expect(!snapshot.report.contains("secret"))
    }

    /// Le compte suit ce que Jalons montre : une relecture tue (vue, ou qui attend le travail de sa session) n'est plus
    /// « à relire », et une question de la boîte de fin de tour compte comme « vous attend » même sur un résumé « completed ».
    @Test func countsWhatJalonsShows() {
        var seen = record("local_a", status: "review_ready", wait: nil)
        seen.silenced = .seen
        var working = record("local_b", status: "review_ready", wait: nil)
        working.silenced = .working
        let snapshot = SessionsSnapshot(records: [
            seen, working,
            record("local_c", status: "completed", wait: .question("Question secrète ?")),
            record("local_d", status: "blocked", wait: .review),
        ], problem: nil)
        #expect(snapshot.report.contains("non archivées : vous attend 1 ; à relire 1 ; terminées 0 ; sans résumé 0\n"))
        #expect(snapshot.report.contains("à relire tues : vues 1 ; travail en cours 1\n"))
    }

    @Test func saysWhatIsMissing() {
        #expect(SessionsSnapshot(records: [], problem: .directoryMissing).report.hasSuffix("problème : dossier introuvable\n"))
        #expect(SessionsSnapshot(records: [], problem: .noRecognizedFiche).report
                .hasSuffix("problème : aucune fiche de session reconnue\n"))
        #expect(SessionsSnapshot(records: [], problem: .directoryUnreadable("Operation not permitted (EPERM)")).report
                .hasSuffix("problème : dossier refusé, Operation not permitted (EPERM)\n"))
        let files = SessionsSnapshot(records: [], problem: .files([
            SessionFileProblem(file: "local_x.json", error: .unknownFormat("statut « zz » inconnu")),
            SessionFileProblem(file: "local_y.json", error: .unreadable("JSON invalide")),
        ]))
        #expect(files.report.hasSuffix("problème : 2 fiches non lues ; local_x.json : statut « zz » inconnu\n"))
    }
}
