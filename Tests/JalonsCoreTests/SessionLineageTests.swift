import Foundation
import Testing
@testable import JalonsCore

/// Ce qu'une fiche dit de l'origine de sa session, pour le rattachement des attentes : la session qui l'a lancée
/// (`spawnedFrom.sessionId`), ses conversations Claude Code (`priorCliSessionIds`, puis `cliSessionId`) et son dossier
/// de départ (`originCwd`). Champs relevés le 07/12/2026 (clés et types) ; une forme inattendue n'est pas une erreur :
/// la session se rattache alors par ses dossiers, comme avant.
@Suite struct SessionLineageTests {
    private let mother: [String: Any] = ["sessionId": "local_mere", "taskId": "task_essai", "title": "Session mère",
                                         "name": "mere-essai", "sideSession": true]

    private func parsed(_ overrides: [String: Any], removing: [String] = []) throws -> SessionRecord {
        try SessionFile.parse(SessionFixtures.data(overrides, removing: removing), id: "local_essai").get()
    }

    @Test func aFicheGivesItsMotherConversationsAndOrigin() throws {
        let record = try parsed(["spawnedFrom": mother, "cliSessionId": "conv-2", "priorCliSessionIds": ["conv-1"],
                                 "originCwd": "/essai/depart", "postTurnSummary": SessionFixtures.summary("blocked")])
        #expect(record.mother == "local_mere")
        #expect(record.conversations == ["conv-1", "conv-2"])
        #expect(record.origin == "/essai/depart")
        #expect(record.citations == nil)
    }

    @Test func aSessionStartedByDjokoHasNoMother() throws {
        let record = try parsed(["cliSessionId": "conv-1"])
        #expect(record.mother == nil)
        #expect(record.conversations == ["conv-1"])
    }

    /// Champ par champ : un champ d'une forme inattendue est ignoré, ses voisins valides restent lus, et la fiche aussi.
    @Test func anUnexpectedLineageIsIgnoredNotAnError() throws {
        let record = try parsed(["spawnedFrom": "texte", "priorCliSessionIds": 3, "cliSessionId": "conv-1", "originCwd": false,
                                 "postTurnSummary": SessionFixtures.summary("blocked", question: "Une question ?")])
        #expect(record.mother == nil)
        #expect(record.conversations == ["conv-1"])
        #expect(record.origin == nil)
        #expect(record.wait == .question("Une question ?"))
        let other = try parsed(["spawnedFrom": ["sessionId": 4], "cliSessionId": 7, "priorCliSessionIds": ["conv-0", 5],
                                "originCwd": "/essai/depart"])
        #expect(other.mother == nil)
        #expect(other.conversations.isEmpty)
        #expect(other.origin == "/essai/depart")
        let third = try parsed(["spawnedFrom": mother, "cliSessionId": 7])
        #expect(third.mother == "local_mere")
    }

    /// Une mère archivée garde sa place dans la chaîne : sa fiche donne encore sa propre mère et ses conversations.
    @Test func anArchivedFicheKeepsItsLineage() throws {
        let record = try parsed(["isArchived": true, "spawnedFrom": mother, "cliSessionId": "conv-9"])
        #expect(record.isArchived)
        #expect(record.mother == "local_mere")
        #expect(record.conversations == ["conv-9"])
    }
}
