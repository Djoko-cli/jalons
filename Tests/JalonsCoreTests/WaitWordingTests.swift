import Foundation
import Testing
@testable import JalonsCore

/// Les textes des attentes : l'âge, le titre et le détail d'une attente, la ligne du menu, l'avertissement des fiches
/// illisibles et le libellé d'accessibilité.
@Suite struct WaitWordingTests {
    private let now = Date(timeIntervalSince1970: 10_000_000)

    private func age(_ seconds: TimeInterval) -> String {
        Wording.waitAge(since: now.addingTimeInterval(-seconds), now: now)
    }

    private func wait(_ kind: SessionWaitKind, title: String = "Session d'essai", ago seconds: TimeInterval = 3 * 86_400,
                      plan: URL? = nil) -> Wait {
        Wait(sessionID: "local_s", sessionTitle: title, kind: kind, since: now.addingTimeInterval(-seconds), plan: plan)
    }

    @Test func theAgeIsInMinutesThenHoursThenDays() {
        #expect(age(30) == "depuis moins d'une minute")
        #expect(age(-120) == "depuis moins d'une minute")
        #expect(age(60) == "depuis 1 min")
        #expect(age(59 * 60 + 59) == "depuis 59 min")
        #expect(age(3_600) == "depuis 1 h")
        #expect(age(23 * 3_600 + 3_599) == "depuis 23 h")
        #expect(age(86_400) == "depuis 1 j")
        #expect(age(3 * 86_400 + 5 * 3_600) == "depuis 3 j")
    }

    @Test func theHeadlineSaysWhatTheSessionWaitsFor() {
        #expect(Presentation.waitHeadline(wait(.question("Une question ?")), now: now) == "Vous attend depuis 3 j")
        #expect(Presentation.waitHeadline(wait(.review, ago: 20 * 60), now: now) == "À relire depuis 20 min")
    }

    @Test func theDetailIsTheQuestionOrTheSessionTitle() {
        #expect(Presentation.waitDetail(wait(.question("Valider la palette ?"))) == "Valider la palette ?")
        #expect(Presentation.waitDetail(wait(.question(""))) == "Question non précisée")
        #expect(Presentation.waitDetail(wait(.review, title: "Prototype prêt")) == "Prototype prêt")
        #expect(Presentation.waitDetail(wait(.review, title: "")) == "Session sans titre")
    }

    @Test func theMenuLineNamesTheRoadmapAndThePhase() {
        #expect(Presentation.waitMenuTitle(wait(.question("Q ?")), roadmapTitle: "Projet", phase: 2, now: now)
                == "Projet · Phase 2 : depuis 3 j")
        #expect(Presentation.waitMenuTitle(wait(.review, ago: 20 * 60), roadmapTitle: "Projet", phase: nil, now: now)
                == "Projet : à relire depuis 20 min")
    }

    @Test func theSessionsWarningSaysWhatWasNotRead() {
        #expect(Presentation.sessionsWarning(.directoryMissing)
                == "État des sessions illisible : dossier des sessions de l'app Claude introuvable")
        #expect(Presentation.sessionsWarning(.noRecognizedFiche)
                == "État des sessions illisible : aucune fiche reconnue dans le dossier de l'app Claude")
        #expect(Presentation.sessionsWarning(.directoryUnreadable("Operation not permitted (EPERM)"))
                == "État des sessions illisible : dossier refusé, Operation not permitted (EPERM)")
        #expect(Presentation.sessionsWarning(.files([
            SessionFileProblem(file: "local_x.json", error: .unknownFormat("statut « zz » inconnu"))]))
                == "État des sessions illisible : local_x.json, statut « zz » inconnu")
        #expect(Presentation.sessionsWarning(.files([
            SessionFileProblem(file: "local_x.json", error: .unreadable("JSON invalide")),
            SessionFileProblem(file: "local_y.json", error: .unreadable("JSON invalide"))]))
                == "État des sessions illisible : 2 fiches non lues, dont local_x.json (JSON invalide)")
    }

    @Test func thePointerNamesTheCountAndTheHomeRoadmap() {
        #expect(Presentation.waitPointerText(count: 1, homeTitle: "Projet") == "1 attente du dépôt sur la frise « Projet »")
        #expect(Presentation.waitPointerText(count: 6, homeTitle: "Projet") == "6 attentes du dépôt sur la frise « Projet »")
    }

    @Test func theAccessibilityLabelCountsTheWaitingSessions() {
        #expect(Wording.waitingSessions(0) == nil)
        #expect(Wording.waitingSessions(1) == "1 session vous attend")
        #expect(Wording.waitingSessions(3) == "3 sessions vous attendent")
    }
}
