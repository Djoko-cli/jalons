import Foundation
import JalonsSnapshot
import Testing
@testable import JalonsCore

/// Les règles « avec vous » et passages relues dans l'instantané (l'iPhone). Les cases sont inventées ; leurs états suivent
/// ceux que le Mac publie (une seule case `.next`, dans la tâche suivante), sauf là où un test isole une seule condition.
@Suite struct AvecToiInstantaneTests {
    /// Une case : libellé, état, marque, et pour un passage le rang de son étape.
    private func etape(_ libelle: String, _ etat: StepState = .todo, marquee: Bool = false,
                       de rang: Int? = nil) -> StepSnapshot {
        StepSnapshot(label: libelle, state: etat, withYou: marquee ? true : nil, passageOf: rang)
    }

    private func tache(_ etapes: [StepSnapshot], suivante: Bool = false) -> TaskSnapshot {
        TaskSnapshot(label: "Tâche 1 : essai", state: .inProgress, count: nil, isNext: suivante, steps: etapes)
    }

    @Test func stepsAndPassagesGroupByTheirRank() {
        let t = tache([etape("A"), etape("B", de: 0), etape("C", de: 0), etape("D"), etape("E", de: 3)])
        #expect(t.groupes == [GroupeLu(etape: 0, passages: [1, 2]), GroupeLu(etape: 3, passages: [4])])
    }

    /// Un rang égaré (hors de la liste, en avant, négatif, ou qui désigne un passage) laisse une étape ordinaire.
    @Test func aStrayPassageRankLeavesAnOrdinaryStep() {
        let egares = tache([etape("A", de: 5), etape("B"), etape("C", de: 0), etape("D", de: -1), etape("E", de: 2)])
        #expect(egares.groupes == (0..<5).map { GroupeLu(etape: $0) })
        let surUnPassage = tache([etape("A"), etape("B", de: 0), etape("C", de: 1)])
        #expect(surUnPassage.groupes == [GroupeLu(etape: 0, passages: [1]), GroupeLu(etape: 2)])
    }

    @Test func theRemainingCountReadsTheMarkedOpenSteps() {
        let t = tache([etape("A", .done, marquee: true), etape("B", .next, marquee: true),
                       etape("C", .deferred, marquee: true), etape("D", .todo, marquee: true), etape("E", .todo)],
                      suivante: true)
        #expect(t.resteAvecVous == 2)
    }

    @Test func aPassageCountIsDoneOverNotDeferred() throws {
        let t = tache([etape("Étape", .done), etape("P1", .done, de: 0), etape("P2", .next, de: 0),
                       etape("P3", .deferred, de: 0), etape("P4", .todo, de: 0)], suivante: true)
        let compte = t.comptePassages(try #require(t.groupes.first))
        #expect(compte.faits == 1)
        #expect(compte.comptes == 3)
    }

    /// Le même groupe se déplie dans la tâche suivante, pas ailleurs ; et dans la tâche suivante, seul le groupe qui
    /// contient l'étape suivante se déplie.
    @Test func passagesUnfoldOnlyInTheNextTask() throws {
        let etapes = [etape("Étape 1", .done), etape("P1", .done, de: 0), etape("P2", .next, de: 0),
                      etape("Étape 2"), etape("P3", de: 3)]
        let suivante = tache(etapes, suivante: true)
        let autre = tache(etapes, suivante: false)
        #expect(suivante.groupes.map(suivante.passagesDepliesParDefaut) == [true, false])
        #expect(autre.groupes.map(autre.passagesDepliesParDefaut) == [false, false])
    }

    @Test func theNextStepAndItsFirstPassageBothCarryTheGlyph() throws {
        let t = tache([etape("A", .next, marquee: true), etape("B", de: 0), etape("C", de: 0)], suivante: true)
        #expect(t.passageSuivant(try #require(t.groupes.first)) == 1)
    }

    /// Une phase cochée ne compte rien sur sa ligne ; ses tâches gardent le compte lu dans leurs cases.
    @Test func aCheckedPhaseCountsNothingButItsTasksKeepTheirs() throws {
        let t = tache([etape("A", .todo, marquee: true)])
        let plan = PlanSnapshot(name: "phase-1-essai.md", title: "Plan d'essai", copyName: nil, checked: 0, total: 1,
                                deferred: 0, tasks: [t], waits: [], looseWithYou: 2)
        func phase(_ etat: PhaseState) -> PhaseSnapshot {
            PhaseSnapshot(number: 1, title: "Socle", state: etat, progress: 0, subtitle: "", subtitleIsWarning: false,
                          plans: [plan], unreadablePlans: [])
        }
        #expect(phase(.done).resteAvecVous == 0)
        #expect(phase(.current).resteAvecVous == 3)
        #expect(phase(.done).plans.flatMap(\.tasks).map(\.resteAvecVous) == [1])
        #expect(phase(.current).plans.flatMap(\.tasks).map(\.resteAvecVous) == [1])
    }
}
