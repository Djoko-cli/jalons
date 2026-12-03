import Foundation
import Testing
@testable import JalonsCore

/// La lecture d'une fiche : ce qu'elle retient, et chaque forme inattendue rendue comme telle, jamais comme « rien
/// n'attend ». Chaque cas sans attente dit sa raison (`status`, `isArchived`).
@Suite struct SessionFileTests {
    private func parse(_ data: Data) -> Result<SessionRecord, SessionReadError> {
        SessionFile.parse(data, id: "local_essai")
    }

    /// La raison d'un format inconnu, ou nil si la fiche n'a pas été refusée pour cela.
    private func formatReason(_ data: Data) -> String? {
        if case .failure(.unknownFormat(let reason)) = parse(data) { return reason }
        return nil
    }

    @Test func aBlockedSessionWaitsWithItsQuestion() throws {
        let record = try parse(SessionFixtures.data(
            ["postTurnSummary": SessionFixtures.summary("blocked", question: "Valider la palette ?")])).get()
        #expect(record.wait == .question("Valider la palette ?"))
        #expect(record.status == "blocked")
        #expect(record.id == "local_essai")
        #expect(record.title == "Session d'essai")
        #expect(record.folders == ["/essai/depot"])
        #expect(record.since == Date(timeIntervalSince1970: 1_764_000_000))
        #expect(record.turn == "tour-1")
        #expect(!record.isArchived)
    }

    @Test func aReviewReadySessionWaitsForAReview() throws {
        let record = try parse(SessionFixtures.data(["postTurnSummary": SessionFixtures.summary("review_ready")])).get()
        #expect(record.wait == .review)
        #expect(record.status == "review_ready")
    }

    @Test func aCompletedSessionWaitsForNothingBecauseItIsCompleted() throws {
        let record = try parse(SessionFixtures.data(["postTurnSummary": SessionFixtures.summary("completed")])).get()
        #expect(record.wait == nil)
        #expect(record.status == "completed")
    }

    @Test func aSessionWithoutSummaryWaitsForNothingBecauseItHasNone() throws {
        let absent = try parse(SessionFixtures.data()).get()
        #expect(absent.wait == nil)
        #expect(absent.status == nil)
        let null = try parse(SessionFixtures.data(["postTurnSummary": NSNull()])).get()
        #expect(null.wait == nil)
        #expect(null.status == nil)
    }

    @Test func aBlockedSessionWithAnEmptyQuestionStillWaits() throws {
        let record = try parse(SessionFixtures.data(["postTurnSummary": SessionFixtures.summary("blocked")])).get()
        #expect(record.wait == .question(""))
    }

    @Test func theShellFoldersComeAfterTheCwd() throws {
        let record = try parse(SessionFixtures.data(
            ["cwd": "/essai", "shellFolders": ["/essai/depot", "/essai/autre"]])).get()
        #expect(record.folders == ["/essai", "/essai/depot", "/essai/autre"])
    }

    @Test func anArchivedSessionIsReadWithoutJudgingItsSummary() throws {
        let record = try parse(SessionFixtures.data(
            ["isArchived": true, "postTurnSummary": SessionFixtures.summary("statut_futur")])).get()
        #expect(record.isArchived)
        #expect(record.wait == nil)
    }

    @Test func aSessionThatWaitsForNothingNeedsNoActivityDate() throws {
        let record = try parse(SessionFixtures.data(removing: ["lastActivityAt"])).get()
        #expect(record.wait == nil)
    }

    @Test func aMissingTitleIsEmpty() throws {
        #expect(try parse(SessionFixtures.data(removing: ["title"])).get().title == "")
    }

    @Test func anUnknownStatusIsAnUnknownFormat() {
        let reason = formatReason(SessionFixtures.data(["postTurnSummary": SessionFixtures.summary("waiting_for_input")]))
        #expect(reason?.contains("waiting_for_input") == true)
    }

    @Test func aSummaryWithoutStatusIsAnUnknownFormat() {
        let reason = formatReason(SessionFixtures.data(["postTurnSummary": ["needs_action": "Une question ?"]]))
        #expect(reason?.contains("status_category") == true)
    }

    @Test func aSummaryThatIsNotAnObjectIsAnUnknownFormat() {
        #expect(formatReason(SessionFixtures.data(["postTurnSummary": "blocked"]))?.contains("postTurnSummary") == true)
    }

    @Test func aQuestionThatIsNotTextIsAnUnknownFormat() {
        let summary: [String: Any] = ["status_category": "blocked", "needs_action": 3]
        #expect(formatReason(SessionFixtures.data(["postTurnSummary": summary]))?.contains("needs_action") == true)
    }

    @Test func aWaitingSessionWithoutActivityDateIsAnUnknownFormat() {
        let reason = formatReason(SessionFixtures.data(["postTurnSummary": SessionFixtures.summary("blocked")],
                                                       removing: ["lastActivityAt"]))
        #expect(reason?.contains("lastActivityAt") == true)
    }

    @Test func anActivityDateThatIsNotInMillisecondsIsAnUnknownFormat() {
        let reason = formatReason(SessionFixtures.data(["lastActivityAt": 1_764_000_000,
                                                        "postTurnSummary": SessionFixtures.summary("blocked")]))
        #expect(reason?.contains("lastActivityAt") == true)
    }

    @Test func aCwdThatIsMissingOrNotTextIsAnUnknownFormat() {
        #expect(formatReason(SessionFixtures.data(removing: ["cwd"]))?.contains("cwd") == true)
        #expect(formatReason(SessionFixtures.data(["cwd": 12]))?.contains("cwd") == true)
    }

    @Test func anArchiveFlagThatIsNotABooleanIsAnUnknownFormat() {
        #expect(formatReason(SessionFixtures.data(["isArchived": 0]))?.contains("isArchived") == true)
        #expect(formatReason(SessionFixtures.data(removing: ["isArchived"]))?.contains("isArchived") == true)
    }

    @Test func shellFoldersThatAreNotAListOfTextIsAnUnknownFormat() {
        #expect(formatReason(SessionFixtures.data(["shellFolders": "/essai"]))?.contains("shellFolders") == true)
        #expect(formatReason(SessionFixtures.data(["shellFolders": [1, 2]]))?.contains("shellFolders") == true)
    }

    @Test func aTitleThatIsNotTextIsAnUnknownFormat() {
        #expect(formatReason(SessionFixtures.data(["title": 5]))?.contains("title") == true)
    }

    @Test func aFicheThatIsNotAnObjectIsAnUnknownFormat() throws {
        #expect(formatReason(try JSONSerialization.data(withJSONObject: [1, 2])) == "la fiche n'est pas un objet JSON")
        #expect(formatReason(Data("null".utf8)) == "la fiche n'est pas un objet JSON")
    }

    @Test func aTruncatedFicheIsUnreadable() {
        let whole = SessionFixtures.data(["postTurnSummary": SessionFixtures.summary("blocked", question: "Une question ?")])
        guard case .failure(.unreadable) = parse(whole.prefix(whole.count / 2)) else {
            Issue.record("une fiche tronquée doit être illisible, pas d'un format inconnu ni lue")
            return
        }
    }
}
