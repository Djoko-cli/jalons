import Foundation
import Testing
@testable import JalonsCore

/// La lecture des fiches avec celle des briefs : seules les sessions qui attendent, et leurs mères, voient leur premier
/// message lu ; le compte rendu de mise au point compte les briefs lus et introuvables, jamais leur contenu.
@Suite(.serialized) struct SessionsScannerBriefsTests {
    private func fiche(conversation: String, category: String, mother: String? = nil) -> Data {
        var overrides: [String: Any] = ["cliSessionId": conversation,
                                        "postTurnSummary": SessionFixtures.summary(category, question: "Une question ?")]
        if let mother { overrides["spawnedFrom"] = ["sessionId": mother, "taskId": "task_essai", "title": "Session mère"] }
        return SessionFixtures.data(overrides)
    }

    /// Une fille qui attend, sa mère qui a fini, et une troisième session qui a fini, sans lien avec elles.
    private func threeSessions(_ folder: SessionsFolder, _ transcripts: TranscriptsFolder, motherBrief: Bool = true) throws {
        try folder.write(fiche(conversation: "conv-fille", category: "blocked", mother: "local_mere"), name: "local_fille.json")
        try folder.write(fiche(conversation: "conv-mere", category: "completed"), name: "local_mere.json")
        try folder.write(fiche(conversation: "conv-autre", category: "completed"), name: "local_autre.json")
        try transcripts.write(conversation: "conv-fille", origin: "/essai/depot", brief: "Corrige a.md")
        if motherBrief { try transcripts.write(conversation: "conv-mere", origin: "/essai/depot", brief: "Conçois b.md") }
        try transcripts.write(conversation: "conv-autre", origin: "/essai/depot", brief: "Autre chose, c.md")
    }

    @Test func waitingSessionsAndTheirMothersGetTheirBriefs() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try threeSessions(folder, transcripts)
        var scanner = SessionsScanner(directory: folder.root, briefs: SessionBriefs(directory: transcripts.root))
        let records = Dictionary(uniqueKeysWithValues: scanner.scan().records.map { ($0.id, $0) })
        #expect(records["local_fille"]?.citations == ["a.md"])
        #expect(records["local_mere"]?.citations == ["b.md"])
        #expect(records["local_autre"]?.citations == nil)
    }

    @Test func withoutAReaderNoBriefIsRead() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try threeSessions(folder, transcripts)
        var scanner = SessionsScanner(directory: folder.root)
        let snapshot = scanner.scan()
        #expect(snapshot.records.allSatisfy { $0.citations == nil })
        #expect(snapshot.briefs == nil)
        #expect(!snapshot.report.contains("brief"))
    }

    @Test func theReportCountsTheBriefsReadAndMissing() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try threeSessions(folder, transcripts, motherBrief: false)
        var scanner = SessionsScanner(directory: folder.root, briefs: SessionBriefs(directory: transcripts.root))
        let snapshot = scanner.scan()
        #expect(snapshot.briefs == BriefsCount(read: 1, missing: 1))
        #expect(snapshot.report.contains("briefs des sessions qui attendent et de leurs mères : lus 1, introuvables 1\n"))
        #expect(!snapshot.report.contains("Corrige"))
    }
}
