import Foundation
import PlanParsing
import Testing
@testable import JalonsCore

/// Les règles « avec vous » et passages (spec des bancs, § 1 à 3), toutes sur des plans inventés. Aucun test n'indexe un
/// résultat peut-être vide : les groupes se comparent par leur forme.
@Suite struct AvecToiTests {
    // MARK: Le marqueur, une forme par test

    @Test func parenthesisClosingMarks() { #expect(AvecToi.isMarked("**Étape 9 (Djoko) : E2, les push.**")) }
    @Test func commaMarks() { #expect(AvecToi.isMarked("Étape 2 (Djoko, sur l'iPhone) : la clé.")) }
    @Test func spaceMarks() { #expect(AvecToi.isMarked("Étape 3 (Djoko présent) : le banc.")) }
    @Test func theMarkerWorksAnywhereInTheText() {
        #expect(AvecToi.isMarked("**Étape 4 :** faire le geste (Djoko) dans le portail"))
        #expect(AvecToi.isMarked("(Djoko) en tête"))
    }
    @Test func aSecondOccurrenceCanMark() { #expect(AvecToi.isMarked("(Djoko-cli) puis (Djoko) ensuite")) }
    @Test func theGitIdentityDoesNotMark() { #expect(!AvecToi.isMarked("Étape 5 (Djoko-cli a poussé) : fait.")) }
    @Test func aLongerNameDoesNotMark() { #expect(!AvecToi.isMarked("Étape 6 (Djokovic) : sans lien.")) }
    @Test func theCaseMatters() { #expect(!AvecToi.isMarked("Étape 7 (djoko) : minuscule.")) }
    @Test func theNameWithoutParenthesisDoesNotMark() { #expect(!AvecToi.isMarked("Étape 8 : Djoko regarde.")) }
    @Test func theNameAtTheEndOfTheTextDoesNotMark() { #expect(!AvecToi.isMarked("Étape 9 (Djoko")) }
    @Test func theNameIsAConstant() { #expect(AvecToi.name == "Djoko") }

    @Test func aMarkerInATaskTitleHasNoEffect() {
        let plan = PlanParser.parse("""
        ### Tâche 1 (Djoko) : le banc

        - [ ] Étape 1 : sans marque
        """)
        #expect(AvecToi.remaining(in: plan.tasks[0]) == 0)
    }

    // MARK: Les passages

    private func box(_ line: Int, _ text: String = "case", checked: Bool = false, deferred: Bool = false,
                     indented: Bool = false) -> ParsedStep {
        ParsedStep(text: text, isChecked: checked, line: line, isDeferred: deferred, isIndented: indented)
    }

    /// « 7>8,9 » : l'étape de la ligne 7 et ses passages des lignes 8 et 9 ; « 10> » sans passage.
    private func shape(_ groups: [StepGroup]) -> [String] {
        groups.map { "\($0.step.line)>" + $0.passages.map { String($0.line) }.joined(separator: ",") }
    }

    @Test func indentedBoxesBelongToTheBoxBeforeThem() {
        let steps = [box(1), box(2, indented: true), box(3, indented: true), box(4), box(5, indented: true)]
        #expect(shape(AvecToi.groups(of: steps)) == ["1>2,3", "4>5"])
    }

    @Test func proseBetweenTheBoxesDoesNotSeparateThem() {
        let plan = PlanParser.parse("""
        ### Tâche 1 : Banc

        - [ ] **Étape 1 : le banc**

        Un paragraphe de prose, des commandes :

        ```
        - [x] dans un bloc de code
        ```

          - [ ] Passage 1 : app fermée.
        """)
        #expect(shape(AvecToi.groups(of: plan.tasks[0].steps)) == ["3>11"])
    }

    @Test func anIndentedBoxWithoutABoxBeforeItStaysAnOrdinaryStep() {
        let steps = [box(1, indented: true), box(2, indented: true), box(3), box(4, indented: true)]
        #expect(shape(AvecToi.groups(of: steps)) == ["1>", "2>", "3>4"])
    }

    @Test func aDeeperIndentStaysAPassageOfTheSameStep() {
        let plan = PlanParser.parse("""
        ### Tâche 1 : Banc

        - [ ] Étape 1
          - [ ] Passage 1
              - [ ] Passage 1.1 : plus profond
          - [ ] Passage 2
        """)
        #expect(shape(AvecToi.groups(of: plan.tasks[0].steps)) == ["3>4,5,6"])
    }

    @Test func aTaskTitleResetsThePassages() {
        let plan = PlanParser.parse("""
        - [ ] Hors tâche 1
          - [ ] Passage hors tâche

        ### Tâche 1 : Un

        - [ ] Étape 1

        ### Tâche 2 : Deux

          - [ ] En retrait sans case avant elle

        - [ ] Étape 2
        """)
        #expect(shape(AvecToi.groups(in: file(plan))).sorted() == ["1>2", "6>", "10>", "12>"].sorted())
    }

    @Test func looseBoxesAfterATaskDoNotJoinTheLooseBoxesBefore() {
        let plan = PlanParser.parse("""
        - [ ] Hors tâche 1

        ### Tâche 1 : Un

        - [ ] Étape 1

        ## Annexe

        - [ ] Case d'annexe

          - [ ] En retrait d'annexe
        """)
        // Les cases hors tâche d'après un titre de tâche forment une autre zone que celles d'avant.
        #expect(shape(AvecToi.groups(in: file(plan))).sorted() == ["1>", "5>", "9>11"].sorted())
    }

    @Test func aNonTaskHeadingCutsTheLooseZonesToo() {
        let plan = PlanParser.parse("""
        - [ ] Hors tâche 1

        ## Annexe

          - [ ] En retrait après le titre

        - [ ] Case d'annexe
        """)
        // Sans case sans retrait entre le titre et lui, le retrait est une étape ordinaire, jamais un passage d'avant.
        #expect(shape(AvecToi.groups(in: file(plan))).sorted() == ["1>", "5>", "7>"].sorted())
    }

    @Test func aPassageKeyIgnoresLinesInsertedAbove() {
        let before = PlanParser.parse("""
        ### Tâche 1 : Un

        - [ ] Étape 1
          - [ ] Passage 1
        - [ ] Étape 2
          - [ ] Passage 2
        """)
        let after = PlanParser.parse("""
        ### Tâche 1 : Un

        - [ ] Étape 1
          - [ ] Passage 1
          - [ ] Passage ajouté en route
        - [ ] Étape 2
          - [ ] Passage 2
        """)
        let keysBefore = Presentation.passagesKeys(taskKey: "x.md#tâche-1-0", groups: AvecToi.groups(of: before.tasks[0].steps))
        let keysAfter = Presentation.passagesKeys(taskKey: "x.md#tâche-1-0", groups: AvecToi.groups(of: after.tasks[0].steps))
        #expect(keysBefore.count == 2)
        #expect(keysBefore == keysAfter)
        #expect(Set(keysBefore).count == 2)
    }

    @Test func aPassageCountIsSpokenInFull() {
        #expect(Wording.passageCountSpoken(checked: 3, total: 6) == "3 passages faits sur 6")
        #expect(Wording.passageCountSpoken(checked: 1, total: 1) == "1 passage fait sur 1")
        #expect(Wording.passageCountSpoken(checked: 0, total: 2) == "0 passage fait sur 2")
    }

    @Test func aPassageCountIsCheckedOverNotDeferred() {
        let group = StepGroup(step: box(1), passages: [
            box(2, checked: true, indented: true), box(3, checked: true, indented: true),
            box(4, checked: true, indented: true), box(5, indented: true), box(6, indented: true),
            box(7, indented: true), box(8, deferred: true, indented: true),
        ])
        #expect(group.checkedPassages == 3)
        #expect(group.totalPassages == 6)
        #expect(Wording.passageCount(checked: 3, total: 6) == "3/6")
    }

    // MARK: Le marqueur et l'héritage

    @Test func aStepIsWithYouByItsOwnBox() {
        #expect(StepGroup(step: box(1, "Étape 1 (Djoko)")).isWithYou)
        #expect(!StepGroup(step: box(1, "Étape 1")).isWithYou)
    }

    @Test func aStepInheritsTheMarkerOfOnePassage() {
        let group = StepGroup(step: box(1, "Étape 1 : sans marque"), passages: [
            box(2, "Passage 1", indented: true), box(3, "Passage 2 (Djoko)", indented: true),
        ])
        #expect(group.isWithYou)
    }

    // MARK: Le compte de ce qui reste

    @Test func theRemainingCountKeepsOnlyOpenMarkedSteps() throws {
        var task = try makeTask(1, [])
        task.steps = [
            box(2, "Étape 1 (Djoko) : à faire"),
            box(3, "Étape 2 (Djoko) : faite", checked: true),
            box(4, "Étape 3 (Djoko) : reportée", deferred: true),
            box(5, "Étape 4 : sans marque"),
        ]
        #expect(AvecToi.remaining(in: task) == 1)
    }

    @Test func aStepCountsOnceWhateverItsPassages() throws {
        var task = try makeTask(1, [])
        task.steps = [
            box(2, "Étape 1 (Djoko)"),
            box(3, "Passage 1 (Djoko)", indented: true), box(4, "Passage 2 (Djoko)", indented: true),
            box(5, "Passage 3 (Djoko)", indented: true),
        ]
        #expect(AvecToi.remaining(in: task) == 1)
    }

    @Test func aStepWhoseOnlyMarkedPassageIsOpenCountsToo() throws {
        var task = try makeTask(1, [])
        task.steps = [box(2, "Étape 1"), box(3, "Passage 1 (Djoko)", indented: true)]
        #expect(AvecToi.remaining(in: task) == 1)
    }

    @Test func aCheckedStepWithAnOpenMarkedPassageDoesNotCount() throws {
        var task = try makeTask(1, [])
        task.steps = [box(2, "Étape 1", checked: true), box(3, "Passage 1 (Djoko)", indented: true)]
        #expect(AvecToi.remaining(in: task) == 0)
    }

    private func plan(_ name: String, tasks: [ParsedTask] = [], loose: [ParsedStep] = []) -> PlanFile {
        PlanFile(url: URL(fileURLWithPath: "/r/docs/superpowers/plans/\(name).md"), title: name, tasks: tasks,
                 looseChecked: 0, looseTotal: 0, looseSteps: loose)
    }

    /// `ParsedTask` n'a pas d'initialiseur public : une tâche vide vient du lecteur.
    private func makeTask(_ number: Int, _ steps: [ParsedStep]) throws -> ParsedTask {
        var task = try #require(PlanParser.parse("### Tâche \(number) : Tâche d'essai\n").tasks.first)
        task.steps = steps
        return task
    }

    private func file(_ parsed: ParsedPlan) -> PlanFile {
        PlanFile(url: URL(fileURLWithPath: "/r/docs/superpowers/plans/x-phase-1-essai.md"), title: parsed.title,
                 tasks: parsed.tasks, looseChecked: parsed.looseChecked, looseTotal: parsed.looseTotal,
                 looseDeferred: parsed.looseDeferred, looseSteps: parsed.looseSteps)
    }

    private func phase(checked: Bool, plans: [PlanFile]) -> Phase {
        Phase(number: 1, title: "essai", isChecked: checked, plans: plans, unreadablePlans: [])
    }

    @Test func aPhaseSumsItsPlansTasksAndLooseBoxes() throws {
        let first = plan("a", tasks: [try makeTask(1, [box(1, "(Djoko)"), box(2, "(Djoko)")]), try makeTask(2, [box(1, "(Djoko)")])],
                         loose: [box(1, "Hors tâche (Djoko)")])
        let second = plan("b", tasks: [try makeTask(1, [box(1, "(Djoko)")])], loose: [box(1, "Hors tâche sans marque")])
        #expect(AvecToi.remaining(in: phase(checked: false, plans: [first, second])) == 5)
    }

    @Test func aCheckedPhaseHasNoCountButItsTasksKeepTheirs() throws {
        let item = try makeTask(1, [box(1, "(Djoko)")])
        let checkedPhase = phase(checked: true, plans: [plan("a", tasks: [item])])
        #expect(AvecToi.remaining(in: checkedPhase) == 0)
        #expect(AvecToi.remaining(in: checkedPhase.plans[0].tasks[0]) == 1)
    }

    // MARK: Rien ne bouge

    /// Un plan inventé avec étapes, passages, cases reportées et cases hors tâche : tous les comptes égalent ceux de la
    /// liste à plat, comme avant les passages.
    @Test func everyCountReadsTheFlatListAsBefore() {
        let parsed = PlanParser.parse("""
        - [x] Hors tâche 1
          - [x] Passage hors tâche
          - [ ] Passage hors tâche 2
        - [-] Hors tâche reportée

        ### Tâche 1 : Banc

        - [x] **Étape 1 (Djoko) : la clé.**
          - [x] Passage 1 : app fermée.
          - [-] Passage 2 : repris plus tard.
          - [ ] Passage 3 : premier plan.
        - [ ] **Étape 2 :** sans marque.

        ### Tâche 2 : Suite

        - [ ] Étape 1
          - [x] Passage 1
        """)
        // Les cases hors tâche valent 2 cochées sur 3, écrites en dur : la liste des tâches se compte à plat.
        let all = parsed.tasks.flatMap(\.steps)
        let flatChecked = all.filter { $0.isChecked && !$0.isDeferred }.count + 2
        let flatTotal = all.filter { !$0.isDeferred }.count + 3
        let one = parsed.tasks[0]
        #expect(one.checked == 2 && one.total == 4 && one.deferred == 1)
        #expect(parsed.tasks[1].checked == 1 && parsed.tasks[1].total == 2)
        #expect(one.steps.filter { !$0.isDeferred }.count == one.total)
        #expect(one.steps.filter { $0.isChecked }.count == one.checked)
        #expect(parsed.looseChecked == 2 && parsed.looseTotal == 3 && parsed.looseDeferred == 1)
        let phase = Phase(number: 1, title: "essai", isChecked: false, plans: [file(parsed)], unreadablePlans: [])
        #expect(phase.steps.checked == flatChecked && phase.steps.total == flatTotal)
        #expect(phase.steps.checked == 5 && phase.steps.total == 9)
        #expect(phase.deferredSteps == 2)
        #expect(phase.progress == Double(flatChecked) / Double(flatTotal))
        #expect(Wording.taskCount(one) == "2/4 · 1 reportée")
    }

    // MARK: Les textes

    @Test func theCountsAreWorded() {
        #expect(Wording.withYou(1) == "encore 1 étape avec vous")
        #expect(Wording.withYou(2) == "encore 2 étapes avec vous")
        #expect(Wording.withYou(14) == "encore 14 étapes avec vous")
        #expect(Wording.withYouRemaining(1) == "1 étape avec vous reste")
        #expect(Wording.withYouRemaining(2) == "2 étapes avec vous restent")
    }

    // MARK: Le dépli par défaut des passages

    private var group: StepGroup {
        StepGroup(step: box(10, checked: true), passages: [
            box(11, checked: true, indented: true), box(12, deferred: true, indented: true),
            box(13, indented: true), box(14, indented: true),
        ])
    }

    @Test func passagesUnfoldWhenTheirGroupHoldsTheNextStep() {
        #expect(Presentation.passagesUnfoldByDefault(group, nextLine: 13))
        #expect(Presentation.passagesUnfoldByDefault(StepGroup(step: box(10), passages: group.passages), nextLine: 10))
        #expect(!Presentation.passagesUnfoldByDefault(group, nextLine: 30))
        #expect(!Presentation.passagesUnfoldByDefault(group, nextLine: nil))
    }

    @Test func theNextPassageIsTheFirstOneNeitherCheckedNorDeferred() {
        #expect(Presentation.nextPassageLine(in: group) == 13)
        #expect(Presentation.nextPassageLine(in: StepGroup(step: box(1), passages: [
            box(2, checked: true, indented: true), box(3, deferred: true, indented: true)])) == nil)
        #expect(Presentation.nextPassageLine(in: StepGroup(step: box(1))) == nil)
    }
}
