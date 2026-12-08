import Foundation
import Testing
@testable import JalonsCore

/// À qui revient un plan d'un dossier `plans/` partagé par plusieurs specs (règle validée par Djoko le 07/12/2026) : au
/// sujet commun des noms, la spec au sujet le plus long ; sans sujet reconnu, à la seule spec du dossier qui a une
/// feuille de route ; entre deux feuilles de route, à personne (« à rattacher »).
@Suite struct PlanOwnershipTests {
    private func spec(_ name: String, roadmap: Bool = true) -> SpecEntry {
        SpecEntry(name: name, hasRoadmap: roadmap)
    }

    @Test func thePlanSubjectIsWhatFollowsTheDateUpToThePhase() {
        #expect(PlanOwnership.subject(ofPlan: "2026-12-07-projet-x-phase-5-widgets.md") == "projet-x")
        #expect(PlanOwnership.subject(ofPlan: "2026-10-05-grange-ios.md") == "grange-ios")
        #expect(PlanOwnership.subject(ofPlan: "2026-12-08-Serre-Chaude-Phase_2.md") == "serre-chaude")
        #expect(PlanOwnership.subject(ofPlan: "projet-x-phase3.md") == "projet-x")
    }

    @Test func aPlanNamedFromItsPhaseHasNoSubject() {
        #expect(PlanOwnership.subject(ofPlan: "2026-10-15-phase-1-socle.md") == nil)
        #expect(PlanOwnership.subject(ofPlan: "phase-2-inventaire.md") == nil)
        #expect(PlanOwnership.subject(ofPlan: "2026-10-15.md") == nil)
    }

    /// « plan1 » n'est pas le mot « phase » : le sujet va jusqu'au bout du nom.
    @Test func withoutPhaseTheSubjectRunsToTheEnd() {
        #expect(PlanOwnership.subject(ofPlan: "2026-01-02-plan1-socle.md") == "plan1-socle")
    }

    @Test func theSpecSubjectDropsTheDateAndDesign() {
        #expect(PlanOwnership.subject(ofSpec: "2026-11-29-projet-x-design.md") == "projet-x")
        #expect(PlanOwnership.subject(ofSpec: "2026-11-04-feuille-de-route.md") == "feuille-de-route")
        #expect(PlanOwnership.subject(ofSpec: "2026-10-18-phase-4-tables-design.md") == "phase-4-tables")
        #expect(PlanOwnership.subject(ofSpec: "SPEC.md") == "spec")
    }

    /// Un vieux plan sans phase porte le sujet d'une vieille spec sans feuille de route.
    @Test func aPlanGoesToTheSpecWhoseSubjectItCarries() {
        let specs = [spec("2026-10-05-grange-design.md", roadmap: false), spec("2026-12-07-atelier-bois-design.md"),
                     spec("2026-12-07-serre-chaude-design.md")]
        #expect(PlanOwnership.owner(ofPlan: "2026-10-05-grange-ios.md", among: specs) == .spec("2026-10-05-grange-design.md"))
        #expect(PlanOwnership.owner(ofPlan: "2026-12-08-serre-chaude-phase-1-a.md", among: specs)
                == .spec("2026-12-07-serre-chaude-design.md"))
    }

    @Test func theLongestSubjectWins() {
        let specs = [spec("2026-01-01-projet-design.md"), spec("2026-02-01-projet-ios-design.md")]
        #expect(PlanOwnership.owner(ofPlan: "2026-03-01-projet-ios-phase-1-a.md", among: specs)
                == .spec("2026-02-01-projet-ios-design.md"))
        #expect(PlanOwnership.owner(ofPlan: "2026-03-01-projet-phase-2-b.md", among: specs)
                == .spec("2026-01-01-projet-design.md"))
    }

    /// « app » ne revient pas à « application » : le sujet se coupe sur un tiret.
    @Test func aSubjectMatchesOnAWholeWord() {
        let specs = [spec("2026-01-01-app-design.md", roadmap: false), spec("2026-01-01-projet-design.md")]
        #expect(PlanOwnership.owner(ofPlan: "2026-03-01-application-phase-1.md", among: specs)
                == .spec("2026-01-01-projet-design.md"))
    }

    /// Les specs de phase n'ont pas de feuille de route, le plan de phase va à la seule qui en a une.
    @Test func aPlanWithoutSubjectGoesToTheOnlyRoadmapOfTheFolder() {
        let specs = [spec("2026-10-15-domaine-design.md"), spec("2026-10-18-phase-4-tables-design.md", roadmap: false),
                     spec("2026-10-23-phase-5-reseau-design.md", roadmap: false)]
        #expect(PlanOwnership.owner(ofPlan: "2026-10-18-phase-4-tables.md", among: specs)
                == .spec("2026-10-15-domaine-design.md"))
        #expect(PlanOwnership.owner(ofPlan: "2026-01-02-plan1-socle.md", among: specs) == .spec("2026-10-15-domaine-design.md"))
    }

    @Test func aPlanWithoutSubjectBetweenTwoRoadmapsIsAmbiguous() {
        let specs = [spec("2026-12-07-atelier-bois-design.md"), spec("2026-12-07-serre-chaude-design.md"),
                     spec("2026-10-05-grange-design.md", roadmap: false)]
        #expect(PlanOwnership.owner(ofPlan: "2026-12-08-phase-1-mesures.md", among: specs)
                == .ambiguous(["2026-12-07-atelier-bois-design.md", "2026-12-07-serre-chaude-design.md"]))
    }

    /// Deux specs au même sujet : celle qui a une feuille de route l'emporte.
    @Test func betweenTwoSpecsOfTheSameSubjectTheRoadmapWins() {
        let specs = [spec("2026-10-05-grange-design.md", roadmap: false), spec("2026-11-01-grange-design.md")]
        #expect(PlanOwnership.owner(ofPlan: "2026-11-02-grange-phase-1.md", among: specs)
                == .spec("2026-11-01-grange-design.md"))
    }

    /// Sans aucune feuille de route connue dans le dossier (liste illisible), la règle d'avant : le plan reste à la spec
    /// suivie.
    @Test func withoutAnyKnownRoadmapTheOwnerIsUnknown() {
        #expect(PlanOwnership.owner(ofPlan: "2026-10-15-phase-1-socle.md", among: []) == .unknown)
        #expect(PlanOwnership.owner(ofPlan: "2026-10-15-phase-1-socle.md",
                                    among: [spec("2026-01-01-a-design.md", roadmap: false)]) == .unknown)
    }
}
