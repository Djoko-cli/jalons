import Foundation
import Testing
@testable import JalonsCore

/// Des lignes de transcription inventées, sur les formes relevées le 08/12/2026 (clés, types et balises, aucune valeur
/// réelle) : le lancement d'un agent en tâche de fond est un résultat d'outil `user` dont `toolUseResult` dit `isAsync`,
/// `async_launched` et `agentId` ; sa fin, une notification `<task-notification>` rangée par la file (`queue-operation`),
/// jointe au tour suivant (`attachment` de type `queued_command`) ou remise (`user`, texte seul) ; son arrêt, le résultat
/// de TaskStop (`toolUseResult.task_id`).
enum AgentLines {
    static let launchTime = "2026-12-08T09:00:00.000Z"
    static let launchDate = Date(timeIntervalSince1970: 1_796_720_400)

    private static func user(_ content: Any, at time: String, result: [String: Any]? = nil) -> String {
        var record: [String: Any] = ["type": "user", "message": ["role": "user", "content": content],
                                     "uuid": "message-essai", "parentUuid": "piece-1", "isSidechain": false,
                                     "cwd": "/essai/depot", "timestamp": time]
        if let result { record["toolUseResult"] = result }
        return TranscriptsFolder.line(record)
    }

    private static func toolResult(_ text: String) -> [[String: Any]] {
        [["type": "tool_result", "tool_use_id": "outil-essai", "content": [["type": "text", "text": text]]]]
    }

    static func launch(_ agent: String, at time: String = launchTime) -> String {
        user(toolResult("Async agent launched successfully.\nagentId: \(agent) (identifiant inventé)\nL'agent travaille."),
             at: time,
             result: ["agentId": agent, "isAsync": true, "status": "async_launched", "description": "Relecture inventée",
                      "prompt": "Consigne inventée", "outputFile": "/essai/sortie-\(agent)", "resolvedModel": "modele-essai",
                      "canContinueAgent": true, "canReadOutputFile": true])
    }

    static func notice(_ task: String) -> String {
        "<task-notification>\n<task-id>\(task)</task-id>\n<tool-use-id>outil-essai</tool-use-id>\n"
            + "<output-file>/essai/sortie-\(task)</output-file>\n<status>completed</status>\n"
            + "<summary>Agent inventé fini</summary>\n</task-notification>"
    }

    static func queued(_ task: String, at time: String = "2026-12-08T09:20:00.000Z") -> String {
        TranscriptsFolder.line(["type": "queue-operation", "operation": "enqueue", "content": notice(task), "timestamp": time])
    }

    static func attached(_ task: String, at time: String = "2026-12-08T09:20:01.000Z") -> String {
        TranscriptsFolder.line(["type": "attachment", "timestamp": time,
                                "attachment": ["type": "queued_command", "prompt": notice(task), "commandMode": "essai",
                                               "origin": ["kind": "essai", "producer": "essai"], "delivery_id": "d-1",
                                               "rowSource": "essai", "runId": "r-1", "source_uuid": "s-1",
                                               "timestamp": time]])
    }

    static func delivered(_ task: String, at time: String = "2026-12-08T09:20:02.000Z") -> String {
        user(notice(task), at: time)
    }

    static func stopped(_ task: String, at time: String = "2026-12-08T09:10:00.000Z") -> String {
        user(toolResult("{\"message\":\"Successfully stopped task: \(task) (inventé)\"}"), at: time,
             result: ["message": "Successfully stopped task: \(task) (inventé)", "task_id": task,
                      "task_type": "local_agent", "command": "Relecture inventée"])
    }

    /// Une commande qui affiche le texte d'un lancement (un `grep` dans une transcription) : ce n'est pas un lancement.
    static func quotedLaunch(_ agent: String) -> String {
        user(toolResult("Async agent launched successfully.\nagentId: \(agent) (cité)"), at: "2026-12-08T09:05:00.000Z",
             result: ["stdout": "Async agent launched successfully.\nagentId: \(agent)", "stderr": "", "interrupted": false,
                      "isImage": false, "noOutputExpected": false])
    }

    /// Un fichier lu qui contient le texte d'une notification : ce n'est pas un retour.
    static func quotedNotice(_ task: String) -> String {
        user(toolResult(notice(task)), at: "2026-12-08T09:06:00.000Z",
             result: ["stdout": notice(task), "stderr": "", "interrupted": false, "isImage": false,
                      "noOutputExpected": false])
    }
}

/// Les agents qu'une session a lancés en tâche de fond et qui ne sont pas revenus : tant qu'il y en a un, depuis moins de
/// `SessionAgents.patience`, sa relecture attend leur retour (choix de Djoko, 08/12/2026).
@Suite struct SessionAgentsTests {
    private func record(conversations: [String] = ["conv-1"]) -> SessionRecord {
        SessionRecord(id: "local_s", title: "Session d'essai", folders: ["/essai/depot"], isArchived: false,
                      status: "review_ready", wait: .review, since: AgentLines.launchDate, turn: "tour",
                      conversations: conversations, origin: "/essai/depot")
    }

    /// Vrai si un agent est dehors dans la transcription faite de `lines`, `after` secondes après le lancement.
    private func out(_ lines: [String], after seconds: TimeInterval = 600, window: Int = SessionAgents.window,
                     conversations: [String] = ["conv-1"]) throws -> Bool {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        try transcripts.write(conversation: conversations.last ?? "conv-1",
                              folder: SessionBriefs.encodedFolder("/essai/depot"),
                              lines: TranscriptsFolder.preamble("conv-1") + [TranscriptsFolder.user("Le brief")] + lines)
        var agents = SessionAgents(directory: transcripts.root, window: window)
        return agents.hasAgentOut(record(conversations: conversations),
                                  now: AgentLines.launchDate.addingTimeInterval(seconds))
    }

    @Test func anAgentLaunchedAndNotBackIsOut() throws {
        #expect(try out([AgentLines.launch("agent-1")]))
    }

    @Test func aQueuedNotificationBringsItBack() throws {
        #expect(try !out([AgentLines.launch("agent-1"), AgentLines.queued("agent-1")]))
    }

    @Test func anAttachedNotificationBringsItBack() throws {
        #expect(try !out([AgentLines.launch("agent-1"), AgentLines.attached("agent-1")]))
    }

    @Test func aDeliveredNotificationBringsItBack() throws {
        #expect(try !out([AgentLines.launch("agent-1"), AgentLines.delivered("agent-1")]))
    }

    @Test func aStoppedAgentIsBack() throws {
        #expect(try !out([AgentLines.launch("agent-1"), AgentLines.stopped("agent-1")]))
    }

    @Test func theNotificationOfAnotherAgentLeavesItOut() throws {
        #expect(try out([AgentLines.launch("agent-1"), AgentLines.launch("agent-2", at: "2026-12-08T09:01:00.000Z"),
                         AgentLines.queued("agent-2")]))
    }

    /// Le plus long agent relevé sur 30 jours a duré 3 h 09 : au-delà de 4 h, un agent sans nouvelle est tenu pour perdu, et
    /// la relecture se montre.
    @Test func anAgentIsAwaitedFourHoursAfterItsLaunch() throws {
        let lines = [AgentLines.launch("agent-1")]
        #expect(try out(lines, after: SessionAgents.patience - 1))
        #expect(try !out(lines, after: SessionAgents.patience))
    }

    @Test func aQuotedLaunchIsNotALaunch() throws {
        #expect(try !out([AgentLines.quotedLaunch("agent-1")]))
    }

    @Test func aQuotedNotificationDoesNotBringItBack() throws {
        #expect(try out([AgentLines.launch("agent-1"), AgentLines.quotedNotice("agent-1")]))
    }

    /// Seule la conversation en cours de la session compte : un agent d'une conversation quittée (`/clear`) n'y reviendra pas.
    @Test func onlyTheCurrentConversationCounts() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        let folder = SessionBriefs.encodedFolder("/essai/depot")
        try transcripts.write(conversation: "conv-ancienne", folder: folder,
                              lines: TranscriptsFolder.preamble("conv-ancienne") + [AgentLines.launch("agent-1")])
        try transcripts.write(conversation: "conv-1", folder: folder,
                              lines: TranscriptsFolder.preamble("conv-1") + [TranscriptsFolder.user("Le brief")])
        var agents = SessionAgents(directory: transcripts.root)
        let out = agents.hasAgentOut(record(conversations: ["conv-ancienne", "conv-1"]),
                                     now: AgentLines.launchDate.addingTimeInterval(600))
        #expect(!out)
    }

    /// Seule la fin de la transcription est relue (un agent revient moins de 5 Mo après son lancement, relevé sur 30
    /// jours) : un lancement plus ancien n'est pas vu, et la relecture se montre.
    @Test func aLaunchBeforeTheReadEndIsNotSeen() throws {
        let filler = (0..<40).map { _ in TranscriptsFolder.user(String(repeating: "x", count: 200)) }
        #expect(try !out([AgentLines.launch("agent-1")] + filler, window: 4_000))
        #expect(try out([AgentLines.launch("agent-1")] + filler, window: 40_000))
    }

    /// Une fin relue qui commence pile au début d'une ligne la garde entière.
    @Test func aLineStartingExactlyAtTheReadEndIsKept() throws {
        let launch = AgentLines.launch("agent-1")
        #expect(try out([TranscriptsFolder.user("Un message plus ancien"), launch], window: launch.utf8.count + 1))
    }

    /// Un agent relancé après son retour (le même identifiant) est de nouveau dehors : l'ordre des lignes décide.
    @Test func anAgentLaunchedAgainAfterItsReturnIsOutAgain() throws {
        #expect(try out([AgentLines.launch("agent-1"), AgentLines.queued("agent-1", at: "2026-12-08T09:01:00.000Z"),
                         AgentLines.launch("agent-1", at: "2026-12-08T09:02:00.000Z")]))
    }

    /// L'identifiant d'un agent sert seulement à apparier son lancement et son retour : n'importe quel caractère.
    @Test func anAgentIdentifierOfAnyFormComesBack() throws {
        #expect(try !out([AgentLines.launch("agent.1@essai"), AgentLines.queued("agent.1@essai")]))
    }

    @Test func withoutTranscriptNoAgentIsOut() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        var agents = SessionAgents(directory: transcripts.root)
        let out = agents.hasAgentOut(record(), now: AgentLines.launchDate)
        #expect(!out)
    }

    @Test func aTranscriptThatGrowsIsReadAgain() throws {
        let transcripts = try TranscriptsFolder()
        defer { transcripts.remove() }
        let folder = SessionBriefs.encodedFolder("/essai/depot")
        let start = TranscriptsFolder.preamble("conv-1") + [TranscriptsFolder.user("Le brief"), AgentLines.launch("agent-1")]
        try transcripts.write(conversation: "conv-1", folder: folder, lines: start)
        var agents = SessionAgents(directory: transcripts.root)
        let now = AgentLines.launchDate.addingTimeInterval(600)
        let before = agents.hasAgentOut(record(), now: now)
        #expect(before)
        try transcripts.write(conversation: "conv-1", folder: folder, lines: start + [AgentLines.queued("agent-1")])
        let after = agents.hasAgentOut(record(), now: now)
        #expect(!after)
    }

    @Test func aLaunchDateWithoutFractionalSecondsIsRead() throws {
        #expect(try out([AgentLines.launch("agent-1", at: "2026-12-08T09:00:00Z")]))
        #expect(try !out([AgentLines.launch("agent-1", at: "2026-12-08T09:00:00Z")], after: SessionAgents.patience))
    }
}
