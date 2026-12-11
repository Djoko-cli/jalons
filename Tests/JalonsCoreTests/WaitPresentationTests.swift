import Foundation
import JalonsSnapshot
import PlanParsing
import Testing
@testable import JalonsCore

/// Les décisions d'affichage des attentes : le glyphe, les attentes d'une phase, la phase d'un plan, la ligne du menu et
/// le libellé d'accessibilité de l'icône. L'avertissement des fiches illisibles est dit sur chaque surface.
@Suite struct WaitPresentationTests {
    private let now = Date(timeIntervalSince1970: 10_000_000)
    private let planA = URL(fileURLWithPath: "/r/wt/docs/superpowers/plans/2026-01-01-phase-2-a.md")
    private let planB = URL(fileURLWithPath: "/r/docs/superpowers/plans/2026-01-01-phase-3-b.md")

    private func wait(_ kind: SessionWaitKind, plan: URL? = nil, id: String = "local_s") -> Wait {
        Wait(sessionID: id, sessionTitle: "Session d'essai", kind: kind, since: now.addingTimeInterval(-7_200), plan: plan)
    }

    private func plan(_ url: URL) -> PlanFile {
        PlanFile(url: url, title: "Plan", tasks: [], looseChecked: 0, looseTotal: 1)
    }

    private var roadmap: Roadmap {
        Roadmap(title: "Projet", specURL: URL(fileURLWithPath: "/r/docs/superpowers/specs/s.md"), phases: [
            Phase(number: 1, title: "socle", isChecked: true, plans: [], unreadablePlans: []),
            Phase(number: 2, title: "inventaire", isChecked: false, plans: [plan(planA)], unreadablePlans: []),
            Phase(number: 3, title: "noms", isChecked: false, plans: [plan(planB)], unreadablePlans: []),
        ], plansDirectoryUnreadable: false, readAt: now)
    }

    /// La carte d'une question dit de quelle session elle vient, au-dessus de la question (retour de Djoko, 07/12/2026) ;
    /// une relecture le dit déjà, son détail est le titre de la session.
    @Test func aQuestionCardShowsItsSessionTitle() {
        #expect(Presentation.waitSessionLine(wait(.question("Valider la palette ?"))) == "Session d'essai")
        var untitled = wait(.question("Valider la palette ?"))
        untitled.sessionTitle = "  "
        #expect(Presentation.waitSessionLine(untitled) == nil)
        #expect(Presentation.waitSessionLine(wait(.review)) == nil)
        #expect(Presentation.waitDetail(wait(.review)) == "Session d'essai")
    }

    @Test func aQuestionTakesTheHandAndAReviewTheGlasses() {
        #expect(Presentation.waitGlyph([]) == nil)
        #expect(Presentation.waitGlyph([wait(.review)]) == .glasses)
        #expect(Presentation.waitGlyph([wait(.review), wait(.question("Q ?"))]) == .hand)
        #expect(WaitGlyph.hand.rawValue == "hand.raised.fill")
        #expect(WaitGlyph.glasses.rawValue == "eyeglasses")
    }

    @Test func aPhaseHoldsTheWaitsOfItsPlans() {
        let waits = [wait(.question("Q ?"), plan: planA, id: "a"), wait(.review, plan: planB, id: "b"), wait(.review, id: "c")]
        #expect(Presentation.waits(waits, in: roadmap.phases[1]).map(\.sessionID) == ["a"])
        #expect(Presentation.waits(waits, in: roadmap.phases[2]).map(\.sessionID) == ["b"])
        #expect(Presentation.waits(waits, in: roadmap.phases[0]).isEmpty)
    }

    @Test func aPlanBelongsToItsPhase() {
        #expect(roadmap.phaseNumber(containing: planA) == 2)
        #expect(roadmap.phaseNumber(containing: planB) == 3)
        #expect(roadmap.phaseNumber(containing: URL(fileURLWithPath: "/ailleurs.md")) == nil)
    }

    @Test func theMenuDetailIsTheQuestionCutToOneLine() {
        let long = String(repeating: "Une question très longue ", count: 10) + "?"
        #expect(Presentation.waitMenuDetail(wait(.question("Valider ?"))) == "Valider ?")
        #expect(Presentation.waitMenuDetail(wait(.question(long)))?.count == 90)
        #expect(Presentation.waitMenuDetail(wait(.question(long)))?.hasSuffix("…") == true)
        #expect(Presentation.waitMenuDetail(wait(.review)) == nil)
    }

    @Test func theIconLabelSaysTheWaitsAndTheUnreadableSessions() {
        let state = RoadmapState.failed(.noSpecChosen)
        #expect(Presentation.accessibilityLabel(state, waitingSessions: 0, sessionsWarning: nil)
                == Presentation.accessibilityLabel(state))
        #expect(Presentation.accessibilityLabel(state, waitingSessions: 2, sessionsWarning: nil)
                == Presentation.accessibilityLabel(state) + " ; 2 sessions vous attendent")
        #expect(Presentation.accessibilityLabel(state, waitingSessions: 0, sessionsWarning: "État des sessions illisible : x")
                == Presentation.accessibilityLabel(state) + " ; état des sessions illisible")
    }

    @Test func theSimpleWaitTextsMatchTheWaitOnes() {
        let since = Date(timeIntervalSince1970: 5_000_000)
        let question = Wait(sessionID: "q", sessionTitle: "Session Q", kind: .question("Valider ?"), since: since, plan: nil)
        let review = Wait(sessionID: "r", sessionTitle: "Session R", kind: .review, since: since, plan: nil)
        for later in [since.addingTimeInterval(3 * 86_400), since.addingTimeInterval(20 * 60)] {
            #expect(Presentation.waitHeadline(question, now: later) == Presentation.waitHeadline(kind: .question, since: since, now: later))
            #expect(Presentation.waitHeadline(review, now: later) == Presentation.waitHeadline(kind: .review, since: since, now: later))
        }
        #expect(Presentation.waitHeadline(kind: .question, since: since, now: since.addingTimeInterval(3 * 86_400)) == "Vous attend depuis 3 j")
        #expect(Presentation.waitHeadline(kind: .review, since: since, now: since.addingTimeInterval(20 * 60)) == "À relire depuis 20 min")
        #expect(Presentation.waitGlyph([question]) == Presentation.waitGlyph(kinds: [.question]))
        #expect(Presentation.waitGlyph([review]) == Presentation.waitGlyph(kinds: [.review]))
        #expect(Presentation.waitGlyph([review, question]) == Presentation.waitGlyph(kinds: [.review, .question]))
        #expect(Presentation.waitGlyph(kinds: []) == nil)
    }
}
