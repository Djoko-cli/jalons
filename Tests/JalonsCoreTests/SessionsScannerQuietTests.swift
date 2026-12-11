import Foundation
import Testing
@testable import JalonsCore

/// Une relecture qui attend encore le travail de sa session ne se montre pas (choix de Djoko, 08/12/2026) : tant qu'une
/// session annexe qu'elle a lancée travaille (son tour est ouvert, `turnOpenAt`), ou qu'un agent lancé en tâche de fond
/// n'est pas revenu (`SessionAgents`). Une question attend Djoko, travail ou non.
@Suite(.serialized) struct SessionsScannerQuietTests {
    private let now = AgentLines.launchDate.addingTimeInterval(600)

    private func fiche(_ category: String, conversation: String = "conv-mere", extra: [String: Any] = [:]) -> Data {
        var overrides: [String: Any] = ["cliSessionId": conversation,
                                        "postTurnSummary": SessionFixtures.summary(category, question: "Une question ?")]
        for (key, value) in extra { overrides[key] = value }
        return SessionFixtures.data(overrides)
    }

    /// En millisecondes : `seconds` avant `now`.
    private func millis(before seconds: TimeInterval) -> Double {
        (now.timeIntervalSince1970 - seconds) * 1000
    }

    /// Une session annexe de `local_mere` : au travail (tour ouvert, dernière activité `idle` secondes avant `now`) ou
    /// arrêtée, avec un résumé ou sans.
    private func sideSession(working: Bool, idle: TimeInterval = 60, category: String? = nil,
                             forkedByDjoko: Bool = false) -> Data {
        var spawned: [String: Any] = ["sessionId": "local_mere", "taskId": "task_essai", "title": "Session mère",
                                      "sideSession": true]
        if forkedByDjoko { spawned["userFork"] = true }
        var overrides: [String: Any] = ["cliSessionId": "conv-fille", "spawnedFrom": spawned]
        if working {
            overrides["turnOpenAt"] = millis(before: idle + 600)
            overrides["lastActivityAt"] = millis(before: idle)
        }
        if let category { overrides["postTurnSummary"] = SessionFixtures.summary(category, question: "Une question ?") }
        return SessionFixtures.data(overrides)
    }

    private func scan(_ files: [String: Data], agents: SessionAgents? = nil) throws -> [String: SessionRecord] {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        for (name, data) in files { try folder.write(data, name: name) }
        var scanner = SessionsScanner(directory: folder.root, agents: agents)
        return Dictionary(uniqueKeysWithValues: scanner.scan(now: now).records.map { ($0.id, $0) })
    }

    @Test func aReviewWhoseSideSessionWorksWaitsForIt() throws {
        let records = try scan(["local_mere.json": fiche("review_ready"),
                                "local_fille.json": sideSession(working: true)])
        #expect(records["local_mere"]?.wait == nil)
        #expect(records["local_mere"]?.silenced == .working)
    }

    @Test func aReviewWhoseSideSessionHasStoppedStillWaits() throws {
        let records = try scan(["local_mere.json": fiche("review_ready"),
                                "local_fille.json": sideSession(working: false, category: "completed")])
        #expect(records["local_mere"]?.wait == .review)
        #expect(records["local_mere"]?.silenced == nil)
    }

    /// Une annexe qui attend Djoko porte sa propre attente ; sa mère se montre aussi, sinon une annexe abandonnée la ferait
    /// taire pour toujours.
    @Test func aReviewWhoseSideSessionWaitsForDjokoStillWaits() throws {
        let records = try scan(["local_mere.json": fiche("review_ready"),
                                "local_fille.json": sideSession(working: false, category: "blocked")])
        #expect(records["local_mere"]?.wait == .review)
        #expect(records["local_fille"]?.wait == .question("Une question ?"))
    }

    @Test func aCopyMadeByDjokoDoesNotSilenceItsSource() throws {
        let records = try scan(["local_mere.json": fiche("review_ready"),
                                "local_fille.json": sideSession(working: true, forkedByDjoko: true)])
        #expect(records["local_mere"]?.wait == .review)
    }

    @Test func aQuestionIsNotSilencedByWork() throws {
        let records = try scan(["local_mere.json": fiche("blocked"), "local_fille.json": sideSession(working: true)])
        #expect(records["local_mere"]?.wait == .question("Une question ?"))
        #expect(records["local_mere"]?.silenced == nil)
    }

    @Test func aReviewWithAnAgentOutWaitsForIt() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try transcripts.write(conversation: "conv-mere", folder: SessionBriefs.encodedFolder("/essai/depot"),
                              lines: TranscriptsFolder.preamble("conv-mere") + [TranscriptsFolder.user("Le brief"),
                                                                                 AgentLines.launch("agent-1")])
        let records = try scan(["local_mere.json": fiche("review_ready")],
                               agents: SessionAgents(directory: transcripts.root))
        #expect(records["local_mere"]?.wait == nil)
        #expect(records["local_mere"]?.silenced == .working)
    }

    @Test func aQuestionIsNotSilencedByAnAgentOut() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try transcripts.write(conversation: "conv-mere", folder: SessionBriefs.encodedFolder("/essai/depot"),
                              lines: TranscriptsFolder.preamble("conv-mere") + [TranscriptsFolder.user("Le brief"),
                                                                                 AgentLines.launch("agent-1")])
        let records = try scan(["local_mere.json": fiche("blocked")], agents: SessionAgents(directory: transcripts.root))
        #expect(records["local_mere"]?.wait == .question("Une question ?"))
    }

    @Test func withoutAnAgentsReaderNoTranscriptSilencesAReview() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try transcripts.write(conversation: "conv-mere", folder: SessionBriefs.encodedFolder("/essai/depot"),
                              lines: TranscriptsFolder.preamble("conv-mere") + [TranscriptsFolder.user("Le brief"),
                                                                                 AgentLines.launch("agent-1")])
        let records = try scan(["local_mere.json": fiche("review_ready")])
        #expect(records["local_mere"]?.wait == .review)
    }

    /// Un tour resté ouvert sans activité depuis 4 h (l'app quittée ou arrêtée en plein tour) ne fait plus taire la mère.
    @Test func aSideSessionIdleForFourHoursNoLongerSilencesItsMother() throws {
        let busy = try scan(["local_mere.json": fiche("review_ready"),
                             "local_fille.json": sideSession(working: true, idle: SessionAgents.patience - 1)])
        #expect(busy["local_mere"]?.silenced == .working)
        let idle = try scan(["local_mere.json": fiche("review_ready"),
                             "local_fille.json": sideSession(working: true, idle: SessionAgents.patience)])
        #expect(idle["local_mere"]?.wait == .review)
    }

    /// Une session au travail sur un nouveau tour tait sa propre relecture, si l'app gardait encore le résumé du tour
    /// précédent ; bornée comme ses annexes.
    @Test func aRunningSessionSilencesItsOwnReview() throws {
        func record(idle: TimeInterval, category: String = "review_ready") throws -> SessionRecord? {
            try scan(["local_mere.json": fiche(category, extra: ["turnOpenAt": millis(before: idle + 600),
                                                                 "lastActivityAt": millis(before: idle)])])["local_mere"]
        }
        #expect(try record(idle: 60)?.silenced == .working)
        #expect(try record(idle: SessionAgents.patience)?.wait == .review)
        #expect(try record(idle: 60, category: "blocked")?.wait == .question("Une question ?"))
    }

    /// Le scanner garde la lecture d'une transcription d'une lecture des fiches à l'autre : une transcription de même taille
    /// et de même date n'est pas relue (16 Mo au plus par transcription, relus seulement quand elle change).
    @Test func aTranscriptUnchangedInSizeAndDateIsNotReadAgain() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try folder.write(fiche("review_ready"), name: "local_mere.json")
        let start = TranscriptsFolder.preamble("conv-mere") + [TranscriptsFolder.user("Le brief")]
        let path = SessionBriefs.encodedFolder("/essai/depot")
        // Une date ronde, posée après chaque écriture : une date relue au-delà de la microseconde ne revient pas à l'identique.
        let date = Date(timeIntervalSince1970: 1_796_000_000)
        let url = try transcripts.write(conversation: "conv-mere", folder: path,
                                        lines: start + [AgentLines.launch("agent-1"), AgentLines.queued("agent-2")])
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        var scanner = SessionsScanner(directory: folder.root, agents: SessionAgents(directory: transcripts.root))
        let first = scanner.scan(now: now).records.first { $0.id == "local_mere" }
        #expect(first?.silenced == .working)
        try transcripts.write(conversation: "conv-mere", folder: path,
                              lines: start + [AgentLines.launch("agent-1"), AgentLines.queued("agent-1")])
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: url.path)
        let second = scanner.scan(now: now).records.first { $0.id == "local_mere" }
        #expect(second?.silenced == .working)
    }

    @Test func theReportCountsTheSilencedReviews() throws {
        let folder = try SessionsFolder()
        defer { folder.remove() }
        try folder.write(fiche("review_ready"), name: "local_mere.json")
        try folder.write(sideSession(working: true), name: "local_fille.json")
        try folder.write(fiche("review_ready", conversation: "conv-vue",
                               extra: ["lastTurnEdgeAt": 1_764_000_000_000, "lastFocusedAt": 1_764_000_060_000]),
                         name: "local_vue.json")
        var scanner = SessionsScanner(directory: folder.root)
        let report = scanner.scan(now: now).report
        #expect(report.contains("non archivées : vous attend 0 ; à relire 0 ; terminées 0 ; sans résumé 1\n"))
        #expect(report.contains("à relire tues : vues 1 ; travail en cours 1\n"))
    }
}
