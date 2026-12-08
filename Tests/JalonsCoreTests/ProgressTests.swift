import Foundation
import Testing
@testable import JalonsCore

@Suite struct ProgressTests {
    func loaded(spec: String, plans: [String: String] = [:]) throws -> Roadmap {
        let folder = try FixtureFolder()
        defer { folder.remove() }
        let url = try folder.writeSpec(spec)
        for (name, text) in plans { try folder.writePlan(text, name: name) }
        guard case .loaded(let roadmap) = RoadmapLoader.load(specURL: url) else {
            throw CancellationError()
        }
        return roadmap
    }

    @Test func phaseProgressComesFromTheRoadmapBoxThenFromThePlanSteps() throws {
        let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": Samples.planPhase2])
        #expect(roadmap.phases[0].progress == 1)
        #expect(roadmap.phases[1].steps.checked == 3)
        #expect(roadmap.phases[1].steps.total == 5)
        #expect(roadmap.phases[1].progress == 0.6)
        #expect(roadmap.phases[2].progress == 0)
        #expect(!roadmap.phases[2].hasPlan)
    }

    @Test func deferredBoxesAreNeitherDoneNorLeft() throws {
        let plan = """
        ### Task 1: Faite, avec une case reportée
        - [x] a
        - [-] b **Reportée en phase 7**
        ### Task 2: En cours
        - [x] a
        - [-] b
        - [ ] c
        - [ ] d
        """
        let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": plan])
        let phase = roadmap.phases[1]
        #expect(phase.steps.checked == 2 && phase.steps.total == 4)
        #expect(phase.deferredSteps == 2)
        #expect(phase.progress == 0.5)
        #expect(phase.tasks.map(\.task.status) == [.done, .inProgress])
        #expect(phase.nextTask?.task.number == 2)
        #expect(phase.nextTask?.task.nextStep?.text == "c")
    }

    /// Le camembert d'une tâche se remplit de la part de ses cases à faire déjà cochées : la même que son compteur, 9/10
    /// donnant 0,9 (demande de Djoko, 06/12/2026).
    @Test func taskProgressIsTheShareOfItsBoxesToDoThatAreChecked() throws {
        for (checked, expected) in [(0, 0.0), (1, 0.1), (9, 0.9), (10, 1.0)] {
            let boxes = (1...10).map { $0 <= checked ? "- [x] Étape \($0)" : "- [ ] Étape \($0)" }
            let plan = "### Tâche 1: Dix étapes\n" + boxes.joined(separator: "\n") + "\n"
            let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": plan])
            let task = try #require(roadmap.phases[1].tasks.first?.task)
            #expect(Wording.taskCount(task) == "\(checked)/10")
            #expect(task.progress == expected, "\(checked)/10 donne \(task.progress)")
        }
    }

    /// Les cases reportées restent hors du camembert, comme hors du compteur « 5/9 · 1 reportée » et de l'avancement des
    /// phases (choix de Djoko, 06/12/2026).
    @Test func deferredBoxesStayOutOfTheTaskProgress() throws {
        let plan = """
        ### Tâche 1: Cinq faites, une reportée, quatre à faire
        - [x] a
        - [x] b
        - [x] c
        - [x] d
        - [x] e
        - [-] f
        - [ ] g
        - [ ] h
        - [ ] i
        - [ ] j
        """
        let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": plan])
        let task = try #require(roadmap.phases[1].tasks.first?.task)
        #expect(Wording.taskCount(task) == "5/9 · 1 reportée")
        #expect(task.progress == 5.0 / 9.0, "5/9 donne \(task.progress)")
    }

    /// Sans case à faire (aucune case, ou seulement des cases reportées), la part vaut 0 : jamais une division par zéro.
    @Test func aTaskWithoutABoxToDoHasNoProgress() throws {
        let plan = "### Tâche 1: Toute reportée\n- [-] a\n- [-] b\n### Tâche 2: Sans case\nTexte.\n"
        let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": plan])
        let progresses = roadmap.phases[1].tasks.map(\.task.progress)
        #expect(progresses == [0, 0], "\(progresses)")
    }

    @Test func onlyDeferredBoxesLeftMeansThePhaseAwaitsSignOff() throws {
        let plan = "### Task 1: A\n- [x] a\n- [-] b\n### Task 2: Toute reportée\n- [-] a\n- [-] b\n"
        let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": plan])
        let phase = roadmap.phases[1]
        #expect(phase.tasks.map(\.task.status) == [.done, .done])
        #expect(phase.nextTask == nil)
        #expect(phase.awaitsSignOff)
        #expect(phase.progress == 1)
        #expect(phase.isMeasurable(in: roadmap))
        #expect(phase.plansWithoutSteps.isEmpty)
        // Un plan dont toutes les cases sont reportées n'est pas « sans case », et compte pour fini.
        let allDeferred = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": "### Task 1: A\n- [-] a\n"])
        #expect(allDeferred.phases[1].plansWithoutSteps.isEmpty)
        #expect(allDeferred.phases[1].progress == 1 && allDeferred.phases[1].awaitsSignOff)
    }

    @Test func everyPhaseWeighsTheSameInTheOverallProgress() throws {
        let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": Samples.planPhase2])
        #expect(abs(roadmap.progress - (1 + 0.6 + 0) / 3) < 1e-9)
        #expect(roadmap.doneCount == 1)
    }

    @Test func theCurrentPhaseIsTheFirstUncheckedOneAndItsNextTaskTheFirstNotDone() throws {
        let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": Samples.planPhase2])
        #expect(roadmap.currentPhase?.number == 2)
        #expect(roadmap.status(of: roadmap.phases[0]) == .done)
        #expect(roadmap.status(of: roadmap.phases[1]) == .current)
        #expect(roadmap.status(of: roadmap.phases[2]) == .upcoming)
        #expect(roadmap.phases[1].tasks.map(\.task.status) == [.done, .inProgress, .todo])
        #expect(roadmap.phases[1].nextTask?.task.number == 2)
        #expect(!roadmap.isFinished)
    }

    @Test func aPhaseWhoseStepsAreAllCheckedAwaitsItsRoadmapBox() throws {
        let plan = "### Task 1: Seule tâche\n- [x] Étape 1\n- [x] Étape 2\n"
        let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": plan])
        #expect(roadmap.phases[1].awaitsSignOff)
        #expect(roadmap.phases[1].progress == 1)
        #expect(roadmap.currentPhase?.number == 2)
        #expect(!roadmap.phases[2].awaitsSignOff)
    }

    @Test func aRoadmapWithEveryPhaseCheckedIsFinished() throws {
        let roadmap = try loaded(spec: "# Fini\n- [x] Phase 1 : a\n- [x] Phase 2 : b\n")
        #expect(roadmap.isFinished)
        #expect(roadmap.currentPhase == nil)
        #expect(roadmap.progress == 1)
    }

    @Test func percentagesAreRoundedButNeverOverclaimed() {
        #expect(Wording.percent(0) == "0\u{202F}%")
        #expect(Wording.percent(0.29) == "29\u{202F}%")
        #expect(Wording.percent(0.6) == "60\u{202F}%")
        #expect(Wording.percent(0.996) == "99\u{202F}%")
        #expect(Wording.percent(1) == "100\u{202F}%")
        #expect(Wording.percent(0.004) == "1\u{202F}%")
    }

    @Test func labelsAreWrittenInFrench() throws {
        let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-inventaire.md": Samples.planPhase2])
        #expect(Wording.phaseLabel(roadmap.phases[1]) == "Phase 2 : Inventaire")
        #expect(Wording.taskLabel(roadmap.phases[1].tasks[1].task) == "Tâche 2 : Corriger l'extracteur")
        #expect(Wording.phasesDone(1, of: 7) == "1 phase terminée sur 7")
        #expect(Wording.phasesDone(3, of: 7) == "3 phases terminées sur 7")
    }

    @Test func aCheckedPhaseIsDoneEvenIfItsPlanIsNot() throws {
        let roadmap = try loaded(spec: "# T\n- [x] Phase 1 : a\n- [ ] Phase 2 : b\n",
                                 plans: ["phase-1-a.md": "### Task 1: X\n- [ ] Étape\n"])
        #expect(roadmap.phases[0].progress == 1)
        #expect(roadmap.status(of: roadmap.phases[0]) == .done)
        #expect(roadmap.currentPhase?.number == 2)
    }

    // MARK: - Plusieurs phases en cours

    /// Quatre phases, la première cochée ; un plan se rattache à sa phase par son nom (`phase-N-….md`).
    static let fourPhases = "# Projet inventé\n\n## Feuille de route\n\n- [x] Phase 1 : fondations\n- [ ] Phase 2 : murs\n"
        + "- [ ] Phase 3 : toiture\n- [ ] Phase 4 : finitions\n"

    func statuses(_ roadmap: Roadmap) -> [PhaseStatus] { roadmap.phases.map { roadmap.status(of: $0) } }

    @Test func aStartedPhaseIsInProgressEvenBeforeThePreviousOneIsFinished() throws {
        // La phase 2 est la courante, à 1/3 ; la phase 3 a commencé (1/4) sans attendre sa fin ; la phase 4, non.
        let roadmap = try loaded(spec: Self.fourPhases, plans: [
            "phase-2-murs.md": "### Task 1: Murs\n- [x] a\n- [ ] b\n- [ ] c\n",
            "phase-3-toiture.md": "### Task 1: Toiture\n- [x] a\n- [ ] b\n- [ ] c\n- [ ] d\n",
            "phase-4-finitions.md": "### Task 1: Finitions\n- [ ] a\n",
        ])
        #expect(statuses(roadmap) == [.done, .current, .current, .upcoming])
        #expect(roadmap.currentPhase?.number == 2)
    }

    @Test func aStartedCurrentPhaseIsInProgressAndUntouchedLaterOnesAreNot() throws {
        let roadmap = try loaded(spec: Self.fourPhases, plans: [
            "phase-2-murs.md": "### Task 1: Murs\n- [x] a\n- [ ] b\n",
            "phase-3-toiture.md": "### Task 1: Toiture\n- [ ] a\n",
        ])
        #expect(statuses(roadmap) == [.done, .current, .upcoming, .upcoming])
        #expect(roadmap.currentPhase?.number == 2)
    }

    @Test func withoutAnyStartedPhaseOnlyTheCurrentOneIsInProgress() throws {
        // Aucune case cochée hors de la phase 1 : la phase 2 reste la seule en cours, à 0 %.
        let roadmap = try loaded(spec: Self.fourPhases, plans: [
            "phase-2-murs.md": "### Task 1: Murs\n- [ ] a\n",
            "phase-3-toiture.md": "### Task 1: Toiture\n- [ ] a\n",
        ])
        #expect(statuses(roadmap) == [.done, .current, .upcoming, .upcoming])
        #expect(roadmap.phases[1].progress == 0)
    }

    @Test func theCurrentPhaseStaysInProgressAtZeroWhenALaterOneHasStarted() throws {
        // La phase 2 n'a pas encore de plan (« Plan à écrire ») ; la phase 3 a commencé.
        let roadmap = try loaded(spec: Self.fourPhases, plans: ["phase-3-toiture.md": "### Task 1: Toiture\n- [x] a\n- [ ] b\n"])
        #expect(statuses(roadmap) == [.done, .current, .current, .upcoming])
        #expect(roadmap.currentPhase?.number == 2)
    }

    @Test func aLaterPhaseWhoseStepsAreAllCheckedIsInProgress() throws {
        // Toutes les cases de la phase 3 sont cochées, pas sa case de la feuille de route : elle est « À valider ».
        let roadmap = try loaded(spec: Self.fourPhases, plans: [
            "phase-2-murs.md": "### Task 1: Murs\n- [x] a\n- [ ] b\n",
            "phase-3-toiture.md": "### Task 1: Toiture\n- [x] a\n- [x] b\n",
        ])
        #expect(roadmap.phases[2].awaitsSignOff)
        #expect(statuses(roadmap) == [.done, .current, .current, .upcoming])
    }

    @Test func everyPhaseInProgressUnfoldsByDefaultOnTheMac() throws {
        // La frise du Mac déplie d'office chaque phase en cours, et une phase qui porte une attente ; pas les autres.
        let roadmap = try loaded(spec: Self.fourPhases, plans: [
            "phase-2-murs.md": "### Task 1: Murs\n- [x] a\n- [ ] b\n",
            "phase-3-toiture.md": "### Task 1: Toiture\n- [x] a\n- [ ] b\n",
        ])
        let unfolded = roadmap.phases.map { Presentation.unfoldsByDefault($0, in: roadmap, hasWaits: false) }
        #expect(unfolded == [false, true, true, false])
        #expect(Presentation.unfoldsByDefault(roadmap.phases[3], in: roadmap, hasWaits: true))
    }

    @Test func aLaterPhaseWithOnlyDeferredStepsIsInProgressToo() throws {
        // Toutes les cases de la phase 3 sont reportées, aucune cochée : elle est « À valider » (progression 1), comme
        // la courante le serait, et se montre en cours.
        let roadmap = try loaded(spec: Self.fourPhases, plans: [
            "phase-2-murs.md": "### Task 1: Murs\n- [x] a\n- [ ] b\n",
            "phase-3-toiture.md": "### Task 1: Toiture\n- [-] a\n- [-] b\n",
        ])
        #expect(roadmap.phases[2].steps.checked == 0)
        #expect(roadmap.phases[2].awaitsSignOff)
        #expect(statuses(roadmap) == [.done, .current, .current, .upcoming])
    }

    /// L'invariant que le résumé, l'icône, le menu et le widget rond supposent depuis que plusieurs phases peuvent être en
    /// cours : la première phase en cours est toujours la courante. Et la règle elle-même : une phase cochée est finie, une
    /// phase entamée est en cours, une phase sans case cochée ne l'est que si elle est la courante. Joué sur les 256
    /// feuilles de quatre phases, chacune cochée, entamée, au plan sans case cochée, ou sans plan.
    @Test func theFirstPhaseInProgressIsAlwaysTheCurrentOne() throws {
        enum Kind: CaseIterable { case checked, started, untouched, withoutPlan }
        var faults: [String] = []
        var combinations = 0
        for a in Kind.allCases { for b in Kind.allCases { for c in Kind.allCases { for d in Kind.allCases {
            let kinds = [a, b, c, d]
            var spec = "# Projet inventé\n\n## Feuille de route\n\n"
            var plans: [String: String] = [:]
            for (index, kind) in kinds.enumerated() {
                let number = index + 1
                spec += "- [\(kind == .checked ? "x" : " ")] Phase \(number) : p\(number)\n"
                if kind == .started { plans["phase-\(number)-p\(number).md"] = "### Task 1: T\n- [x] a\n- [ ] b\n" }
                if kind == .untouched { plans["phase-\(number)-p\(number).md"] = "### Task 1: T\n- [ ] a\n" }
            }
            let roadmap = try loaded(spec: spec, plans: plans)
            combinations += 1
            let found = statuses(roadmap)
            let firstUnchecked = kinds.firstIndex { $0 != .checked }
            let expected: [PhaseStatus] = kinds.enumerated().map { index, kind in
                switch kind {
                case .checked: .done
                case .started: .current
                case .untouched, .withoutPlan: index == firstUnchecked ? .current : .upcoming
                }
            }
            if found != expected { faults.append("\(kinds) : \(found), attendu \(expected)") }
            let firstInProgress = zip(roadmap.phases, found).first { $0.1 == .current }?.0.number
            if firstInProgress != roadmap.currentPhase?.number {
                faults.append("\(kinds) : première en cours \(firstInProgress.map(String.init) ?? "aucune"), "
                              + "courante \(roadmap.currentPhase.map { String($0.number) } ?? "aucune")")
            }
        }}}}
        #expect(combinations == 256)
        #expect(faults.isEmpty, "\(faults.count) écarts, dont : \(faults.prefix(3).joined(separator: " | "))")
    }

    @Test func theFileOrderDecidesWhenNumbersAreOutOfOrder() throws {
        let roadmap = try loaded(spec: "# T\n- [x] Phase 3 : c\n- [ ] Phase 1 : a\n- [ ] Phase 7 : g\n")
        #expect(roadmap.phases.map(\.number) == [3, 1, 7])
        #expect(roadmap.currentPhase?.number == 1)
        #expect(roadmap.status(of: roadmap.phases[2]) == .upcoming)
    }

    @Test func theNextTaskSpansSeveralPlansAndSkipsTasksWithoutBoxes() throws {
        let first = "# Premier plan\n### Task 1: Alpha\n- [x] Étape\n### Task 2: Sans case\nTexte.\n"
        let second = "# Second plan\n### Task 1: Gamma\n- [ ] Étape\n"
        let roadmap = try loaded(spec: Samples.spec, plans: ["phase-2-a.md": first, "phase-2-b.md": second])
        let phase = roadmap.phases[1]
        #expect(phase.tasks.map(\.task.title) == ["Alpha", "Sans case", "Gamma"])
        #expect(phase.nextTask?.task.title == "Gamma")
        #expect(Presentation.taskLabel(phase.nextTask!, in: phase) == "Second plan · Tâche 1 : Gamma")
    }

    @Test func otherLabels() throws {
        let roadmap = try loaded(spec: "# T\n- [ ] Phase 4\n")
        #expect(Wording.phaseLabel(roadmap.phases[0]) == "Phase 4")
        let url = URL(fileURLWithPath: "/tmp/s.md")
        #expect(Wording.failure(.noSpecChosen) == "Aucune feuille de route choisie")
        #expect(Wording.failure(.specUnreadable(url)) == "Feuille de route illisible ou introuvable : s.md")
        #expect(Wording.failure(.noPhases(url)) == "Aucune case « Phase N : … » dans s.md")
        var components = DateComponents()
        components.year = 2026; components.month = 1; components.day = 2; components.hour = 14; components.minute = 32
        let date = Calendar.current.date(from: components)!
        #expect(Wording.updated(date) == "Mis à jour à 14:32")
    }
}
