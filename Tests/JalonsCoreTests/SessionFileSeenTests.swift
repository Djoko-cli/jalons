import Foundation
import Testing
@testable import JalonsCore

/// Le statut d'une fiche lu comme l'app Claude le montre, et la relecture que Djoko a déjà vue (choix de Djoko,
/// 08/12/2026) : « à relire » se tait dès qu'il a ouvert la session après la fin de son tour (`lastFocusedAt` postérieur
/// à `lastTurnEdgeAt`, ou à `lastActivityAt` quand la fiche ne donne pas le premier) ; une question attend sa réponse,
/// vue ou non.
@Suite struct SessionFileSeenTests {
    /// La fin du tour, en millisecondes depuis 1970.
    private let end: Double = 1_765_000_000_000

    private func parse(_ overrides: [String: Any], removing: [String] = []) throws -> SessionRecord {
        try SessionFile.parse(SessionFixtures.data(overrides, removing: removing), id: "local_essai").get()
    }

    private func formatReason(_ overrides: [String: Any]) -> String? {
        if case .failure(.unknownFormat(let reason)) = SessionFile.parse(SessionFixtures.data(overrides), id: "local_essai") {
            return reason
        }
        return nil
    }

    /// Une relecture dont le tour finit à `end` (dernière activité 5 s plus tard), ouverte par Djoko à `focused`.
    private func review(focusedAt focused: Double?, edge: Double? = nil) throws -> SessionRecord {
        var overrides: [String: Any] = ["postTurnSummary": SessionFixtures.summary("review_ready"),
                                        "lastActivityAt": end + 5_000, "lastTurnEdgeAt": edge ?? end]
        if let focused { overrides["lastFocusedAt"] = focused }
        return try parse(overrides)
    }

    // MARK: la relecture vue

    @Test func aReviewOpenedAfterTheEndOfItsTurnIsSeen() throws {
        let record = try review(focusedAt: end + 60_000)
        #expect(record.wait == nil)
        #expect(record.silenced == .seen)
        #expect(record.status == "review_ready")
    }

    @Test func aReviewOpenedBeforeTheEndOfItsTurnStillWaits() throws {
        let record = try review(focusedAt: end - 60_000)
        #expect(record.wait == .review)
        #expect(record.silenced == nil)
    }

    @Test func aReviewNeverOpenedStillWaits() throws {
        let record = try review(focusedAt: nil)
        #expect(record.wait == .review)
        #expect(record.silenced == nil)
    }

    /// Ouverte à l'instant même où le tour finit, elle n'a pas été ouverte après : la bascule est une milliseconde plus tard.
    @Test func theSwitchIsOneMillisecondAfterTheEnd() throws {
        #expect(try review(focusedAt: end).wait == .review)
        #expect(try review(focusedAt: end + 1).silenced == .seen)
    }

    /// La fin du tour est le passage de la session à l'arrêt (`lastTurnEdgeAt`) : ouverte après lui, elle est vue, même si
    /// sa dernière activité (le résumé écrit ensuite) est plus tardive.
    @Test func theTurnEdgeIsTheEndOfTheTurn() throws {
        #expect(try review(focusedAt: end + 1_000).silenced == .seen)
    }

    @Test func withoutTurnEdgeTheLastActivityIsTheEnd() throws {
        func record(focused: Double) throws -> SessionRecord {
            try parse(["postTurnSummary": SessionFixtures.summary("review_ready"), "lastActivityAt": end,
                       "lastFocusedAt": focused], removing: ["lastTurnEdgeAt"])
        }
        #expect(try record(focused: end + 1).silenced == .seen)
        #expect(try record(focused: end).wait == .review)
    }

    @Test func aQuestionOpenedAfterTheEndOfItsTurnStillWaits() throws {
        let record = try parse(["postTurnSummary": SessionFixtures.summary("blocked", question: "Valider la teinte ?"),
                                "lastActivityAt": end, "lastTurnEdgeAt": end, "lastFocusedAt": end + 60_000])
        #expect(record.wait == .question("Valider la teinte ?"))
        #expect(record.silenced == nil)
    }

    // MARK: le statut lu comme l'app (relevé le 08/12/2026 dans son code)

    private func wrapUp(_ question: String? = nil) -> [String: Any] {
        var box: [String: Any] = ["description": "Récapitulatif inventé"]
        if let question { box["needsUser"] = question }
        return box
    }

    @Test func aWrapUpQuestionMakesACompletedSessionWait() throws {
        let record = try parse(["postTurnSummary": SessionFixtures.summary("completed"),
                                "turnWrapUp": wrapUp("Choisir la teinte ?")])
        #expect(record.wait == .question("Choisir la teinte ?"))
        #expect(record.status == "completed")
    }

    @Test func theWrapUpQuestionWinsOverTheSummaryQuestion() throws {
        let record = try parse(["postTurnSummary": SessionFixtures.summary("blocked", question: "Question du résumé ?"),
                                "turnWrapUp": wrapUp("Question de la boîte ?")])
        #expect(record.wait == .question("Question de la boîte ?"))
    }

    @Test func aWrapUpWithoutQuestionTurnsABlockedSummaryIntoAReview() throws {
        let record = try parse(["postTurnSummary": SessionFixtures.summary("blocked", question: "Une question ?"),
                                "turnWrapUp": wrapUp()])
        #expect(record.wait == .review)
    }

    @Test func aWrapUpWithoutQuestionTurnsANeedInputSummaryIntoAReview() throws {
        let record = try parse(["postTurnSummary": SessionFixtures.summary("need_input", question: "Une question ?"),
                                "turnWrapUp": wrapUp()])
        #expect(record.wait == .review)
    }

    @Test func aWrapUpWithoutQuestionKeepsTheOtherSummaries() throws {
        #expect(try parse(["postTurnSummary": SessionFixtures.summary("completed"), "turnWrapUp": wrapUp()]).wait == nil)
        #expect(try parse(["postTurnSummary": SessionFixtures.summary("review_ready"), "turnWrapUp": wrapUp()]).wait
                == .review)
    }

    @Test func aWrapUpQuestionWithoutSummaryWaits() throws {
        #expect(try parse(["turnWrapUp": wrapUp("Une question ?")]).wait == .question("Une question ?"))
        #expect(try parse(["turnWrapUp": wrapUp()]).wait == nil)
    }

    /// Un tour en échec est pour Djoko, comme l'app le juge (choix de Djoko, 08/12/2026) : sa question s'il en pose une,
    /// celle de la boîte d'abord, puis celle du résumé ; sinon une relecture.
    @Test func aFailedTurnAsksItsWrapUpQuestionFirst() throws {
        let record = try parse(["postTurnSummary": SessionFixtures.summary("failed", question: "Question du résumé ?"),
                                "turnWrapUp": wrapUp("Revenir en arrière ?")])
        #expect(record.wait == .question("Revenir en arrière ?"))
    }

    @Test func aFailedTurnAsksItsSummaryQuestionWithoutWrapUpQuestion() throws {
        #expect(try parse(["postTurnSummary": SessionFixtures.summary("failed", question: "Réessayer ?")]).wait
                == .question("Réessayer ?"))
        #expect(try parse(["postTurnSummary": SessionFixtures.summary("failed", question: "Réessayer ?"),
                           "turnWrapUp": wrapUp()]).wait == .question("Réessayer ?"))
    }

    @Test func aFailedTurnWithoutQuestionIsToReviewUntilSeen() throws {
        #expect(try parse(["postTurnSummary": SessionFixtures.summary("failed")]).wait == .review)
        #expect(try parse(["postTurnSummary": SessionFixtures.summary("failed"), "turnWrapUp": wrapUp("  ")]).wait == .review)
        let seen = try parse(["postTurnSummary": SessionFixtures.summary("failed"), "lastActivityAt": end,
                              "lastTurnEdgeAt": end, "lastFocusedAt": end + 1])
        #expect(seen.silenced == .seen)
    }

    @Test func needInputIsAQuestion() throws {
        let record = try parse(["postTurnSummary": SessionFixtures.summary("need_input", question: "Quelle teinte ?")])
        #expect(record.wait == .question("Quelle teinte ?"))
    }

    @Test func waitingWaitsForNothing() throws {
        #expect(try parse(["postTurnSummary": SessionFixtures.summary("waiting")]).wait == nil)
    }

    // MARK: ce que la fiche dit de son travail

    @Test func aSessionWithAnOpenTurnIsRunning() throws {
        #expect(try parse(["turnOpenAt": end]).isRunning)
        #expect(try !parse([:]).isRunning)
    }

    /// Une session lancée par une autre (`spawnedFrom`) en est l'annexe, sauf la copie que Djoko a faite lui-même
    /// (`userFork`), relevée avec les mêmes champs le 08/12/2026.
    @Test func aSideSessionIsSpawnedFromAnotherButNotForkedByDjoko() throws {
        let spawned: [String: Any] = ["sessionId": "local_mere", "taskId": "task_essai", "title": "Session mère"]
        #expect(try parse(["spawnedFrom": spawned]).isSideSession)
        #expect(try parse(["spawnedFrom": spawned.merging(["sideSession": true]) { $1 }]).isSideSession)
        #expect(try !parse(["spawnedFrom": spawned.merging(["sideSession": true, "userFork": true]) { $1 }]).isSideSession)
        #expect(try !parse([:]).isSideSession)
    }

    // MARK: formes inattendues

    @Test func aFocusDateThatIsNotANumberIsAnUnknownFormat() {
        #expect(formatReason(["lastFocusedAt": "hier"])?.contains("lastFocusedAt") == true)
    }

    /// Des secondes au lieu de millisecondes feraient passer chaque relecture pour vue, ou jamais : une autre unité est une
    /// forme inconnue, pas une date.
    @Test func focusAndTurnEdgeDatesNotInMillisecondsAreAnUnknownFormat() {
        #expect(formatReason(["lastFocusedAt": 1_765_000_000])?.contains("lastFocusedAt") == true)
        #expect(formatReason(["lastTurnEdgeAt": 1_765_000_000])?.contains("lastTurnEdgeAt") == true)
        #expect(formatReason(["lastFocusedAt": 1_765_000_000_000_000])?.contains("lastFocusedAt") == true)
    }

    @Test func aWrapUpThatIsNotAnObjectIsAnUnknownFormat() {
        #expect(formatReason(["turnWrapUp": "Une question ?"])?.contains("turnWrapUp") == true)
    }

    @Test func aWrapUpQuestionThatIsNotTextIsAnUnknownFormat() {
        #expect(formatReason(["turnWrapUp": ["needsUser": 3]])?.contains("needsUser") == true)
    }
}
