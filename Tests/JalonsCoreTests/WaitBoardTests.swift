import Foundation
import Testing
@testable import JalonsCore

/// Le rattachement des sessions aux feuilles suivies (spec, § 2, choix validés le 03/12/2026) : le plan précis dans la
/// copie d'un seul plan, sinon la feuille entière dans le dépôt de la spec ; `cwd` puis `shellFolders` ; une attente sur
/// un plan précis n'est pas répétée dans l'en-tête des autres feuilles du même dépôt. Chaque cas sans attente dit sa
/// raison (`WaitOutcome`).
@Suite struct WaitBoardTests {
    private let planA = URL(fileURLWithPath: "/r/.superpowers/wt-a/docs/superpowers/plans/2026-01-01-phase-2-a.md")
    private let planB = URL(fileURLWithPath: "/r/.superpowers/wt-a/docs/superpowers/plans/2026-01-01-phase-3-b.md")

    private func place(repository: String = "/r/.git", plans: [URL] = [], hosts: Bool = true) -> WaitPlace {
        WaitPlace(repository: repository, copyRoots: ["/r", "/r/.superpowers/wt-a", "/r/.superpowers/wt-vide"],
                  plansByCopy: plans.isEmpty ? [:] : ["/r/.superpowers/wt-a": plans], hostsWaits: hosts)
    }

    private func session(_ folders: [String], kind: SessionWaitKind? = .question("Une question ?"),
                         archived: Bool = false, id: String = "local_s", since: TimeInterval = 1_000) -> SessionRecord {
        SessionRecord(id: id, title: "Session \(id)", folders: folders, isArchived: archived,
                      status: kind == nil ? "completed" : "blocked", wait: kind,
                      since: Date(timeIntervalSince1970: since), turn: "tour")
    }

    private func outcome(_ session: SessionRecord, _ place: WaitPlace) -> WaitOutcome? {
        WaitBoard.outcomes(of: session, in: [("feuille", place)])["feuille"]
    }

    private func shownPlan(_ outcome: WaitOutcome?) -> URL?? {
        if case .shown(let wait) = outcome { return .some(wait.plan) }
        return nil
    }

    @Test func aSessionInTheCopyOfASinglePlanWaitsOnThatPlan() {
        #expect(shownPlan(outcome(session(["/r/.superpowers/wt-a/Sources"]), place(plans: [planA]))) == .some(planA))
    }

    @Test func aSessionInTheSpecsCopyWaitsOnTheWholeRoadmap() {
        #expect(shownPlan(outcome(session(["/r/docs"]), place(plans: [planA]))) == .some(nil))
    }

    @Test func aSessionInACopyWhereTwoPlansAreReadWaitsOnTheWholeRoadmap() {
        #expect(shownPlan(outcome(session(["/r/.superpowers/wt-a"]), place(plans: [planA, planB]))) == .some(nil))
    }

    @Test func aSessionInACopyWithoutPlanWaitsOnTheWholeRoadmap() {
        #expect(shownPlan(outcome(session(["/r/.superpowers/wt-vide"]), place(plans: [planA]))) == .some(nil))
    }

    @Test func aSessionStartedInAParentFolderIsAttachedByItsShellFolder() {
        #expect(shownPlan(outcome(session(["/parent", "/r/Sources"]), place())) == .some(nil))
    }

    @Test func aShellFolderInThePlansCopyWinsOverTheCwd() {
        #expect(shownPlan(outcome(session(["/r", "/r/.superpowers/wt-a"]), place(plans: [planA]))) == .some(planA))
    }

    /// `folders` = le `cwd`, puis `shellFolders`, où l'app range le dossier ajouté le plus récemment en tête (constaté le
    /// 03/12/2026) : la session partie de la copie du plan vers la copie principale attend sur la feuille entière.
    @Test func theNewestFolderOfTheRepositoryDecides() {
        #expect(shownPlan(outcome(session(["/r/.superpowers/wt-a", "/r"]), place(plans: [planA]))) == .some(nil))
    }

    @Test func theNewestShellFolderComesFirst() {
        let planC = URL(fileURLWithPath: "/r/.superpowers/wt-b/docs/superpowers/plans/2026-01-01-phase-2-c.md")
        let place = WaitPlace(repository: "/r/.git", copyRoots: ["/r", "/r/.superpowers/wt-a", "/r/.superpowers/wt-b"],
                              plansByCopy: ["/r/.superpowers/wt-a": [planA], "/r/.superpowers/wt-b": [planC]])
        #expect(shownPlan(outcome(session(["/parent", "/r/.superpowers/wt-b", "/r/.superpowers/wt-a"]), place))
                == .some(planC))
    }

    @Test func aSessionOutsideTheRepositoryIsOutside() {
        #expect(outcome(session(["/ailleurs"]), place()) == .outside)
    }

    @Test func aFolderThatOnlySharesAPrefixIsOutside() {
        #expect(outcome(session(["/r-autre/Sources"]), place()) == .outside)
    }

    @Test func anArchivedSessionIsArchivedEvenIfItWaits() {
        #expect(outcome(session(["/r"], archived: true), place()) == .archived)
    }

    @Test func aSessionThatWaitsForNothingIsNotWaiting() {
        #expect(outcome(session(["/r"], kind: nil), place()) == .notWaiting)
    }

    @Test func aPreciseWaitIsNotRepeatedOnTheOtherRoadmapsOfTheRepository() {
        let outcomes = WaitBoard.outcomes(of: session(["/r/.superpowers/wt-a"]),
                                          in: [("a", place(plans: [planA])), ("b", place())])
        #expect(shownPlan(outcomes["a"]) == .some(planA))
        #expect(outcomes["b"] == .onAPlanElsewhere)
        // Une attente sur un plan précis ne laisse aucun renvoi sur les autres frises du dépôt.
        let layout = WaitBoard.assign([session(["/r/.superpowers/wt-a"])], to: [("a", place(plans: [planA])), ("b", place())])
        #expect(layout.pointers["b"] == nil)
    }

    /// Sans plan précis, une seule frise du dépôt porte l'attente : la première dans l'ordre donné (celui du menu, la
    /// principale d'abord) ; les autres y renvoient (choix de Djoko, 03/12/2026).
    @Test func withoutAPreciseWaitOnlyTheFirstRoadmapOfTheRepositoryShowsIt() {
        let outcomes = WaitBoard.outcomes(of: session(["/r"]), in: [("a", place()), ("b", place())])
        #expect(shownPlan(outcomes["a"]) == .some(nil))
        #expect(outcomes["b"] == .onAnotherRoadmap("a"))
    }

    @Test func theFirstRoadmapIsTheFirstInTheGivenOrder() {
        let outcomes = WaitBoard.outcomes(of: session(["/r"]), in: [("b", place()), ("a", place())])
        #expect(shownPlan(outcomes["b"]) == .some(nil))
        #expect(outcomes["a"] == .onAnotherRoadmap("b"))
    }

    /// Une feuille illisible (spec renommée, sans phase) ne montre pas d'attentes : elle n'accueille pas celles du dépôt.
    @Test func aRoadmapThatCannotBeReadDoesNotHostTheWaits() {
        let outcomes = WaitBoard.outcomes(of: session(["/r"]), in: [("a", place(hosts: false)), ("b", place())])
        #expect(outcomes["a"] == .onAnotherRoadmap("b"))
        #expect(shownPlan(outcomes["b"]) == .some(nil))
    }

    @Test func whenNoRoadmapOfTheRepositoryCanBeReadTheFirstStillHostsTheWaits() {
        let outcomes = WaitBoard.outcomes(of: session(["/r"]),
                                          in: [("a", place(hosts: false)), ("b", place(hosts: false))])
        #expect(shownPlan(outcomes["a"]) == .some(nil))
        #expect(outcomes["b"] == .onAnotherRoadmap("a"))
    }

    @Test func theOtherRoadmapsOfTheRepositoryPointToTheFirst() {
        let layout = WaitBoard.assign([session(["/r"], id: "local_1", since: 1_000),
                                       session(["/r"], kind: .review, id: "local_2", since: 2_000),
                                       session(["/r/.superpowers/wt-a"], id: "local_3")],
                                      to: [("a", place()), ("b", place()), ("c", place(plans: [planA]))])
        #expect(layout.waits["a"]?.map(\.sessionID) == ["local_1", "local_2"])
        #expect(layout.waits["b"] == nil)
        #expect(layout.waits["c"]?.map(\.sessionID) == ["local_3"])
        #expect(layout.pointers["a"] == nil)
        #expect(layout.pointers["b"] == WaitPointer(homeKey: "a", waits: layout.waits["a"] ?? []))
        #expect(layout.pointers["c"] == WaitPointer(homeKey: "a", waits: layout.waits["a"] ?? []))
    }

    @Test func anotherRepositoryKeepsItsWholeRoadmapWait() {
        let other = WaitPlace(repository: "/x/.git", copyRoots: ["/x"], plansByCopy: [:])
        let outcomes = WaitBoard.outcomes(of: session(["/r/.superpowers/wt-a", "/x/docs"]),
                                          in: [("a", place(plans: [planA])), ("x", other)])
        #expect(shownPlan(outcomes["a"]) == .some(planA))
        #expect(shownPlan(outcomes["x"]) == .some(nil))
    }

    @Test func waitsCarryTheSessionAndAreSortedFromTheOldest() {
        let board = WaitBoard.assign([session(["/r"], kind: .review, id: "local_recente", since: 2_000),
                                      session(["/r"], id: "local_ancienne", since: 1_000),
                                      session(["/ailleurs"], id: "local_dehors")], to: [("feuille", place())]).waits
        #expect(board["feuille"]?.map(\.sessionID) == ["local_ancienne", "local_recente"])
        #expect(board["feuille"]?.first?.sessionTitle == "Session local_ancienne")
        #expect(board["feuille"]?.last?.kind == .review)
        #expect(board["feuille"]?.first?.since == Date(timeIntervalSince1970: 1_000))
    }

    @Test func aPlaceKnowsTheCopiesAndThePlansReadInEachOne() throws {
        let copies = try GitCopies()
        defer { copies.remove() }
        let spec = try copies.write(Samples.spec, to: "docs/superpowers/specs/2026-01-01-projet-design.md", in: copies.main)
        try copies.write(Samples.planPhase2, to: "docs/superpowers/plans/2026-01-01-phase-2-inventaire.md", in: copies.main)
        let copy = try copies.addCopy("copie-a", branch: "a")
        let advanced = Samples.planPhase2.replacingOccurrences(of: "- [ ] Étape 2", with: "- [x] Étape 2")
        let plan = try copies.write(advanced, to: "docs/superpowers/plans/2026-01-01-phase-2-inventaire.md", in: copy)

        guard case .loaded(let roadmap) = RoadmapLoader.load(specURL: spec) else {
            Issue.record("la spec inventée doit se lire")
            return
        }
        let place = WaitPlace(specURL: spec, roadmap: roadmap)
        let main = canonicalPath(copies.main)
        #expect(place.repository == main + "/.git")
        #expect(place.copyRoots == [main, canonicalPath(copy)])
        #expect(place.plansByCopy[canonicalPath(copy)]?.map(\.lastPathComponent) == [plan.lastPathComponent])
        #expect(place.hostsWaits)
    }

    @Test func outsideGitThePlaceIsTheFolderHoldingDocs() throws {
        let folder = try FixtureFolder()
        defer { folder.remove() }
        let spec = try folder.writeSpec(Samples.spec)
        let place = WaitPlace(specURL: spec, roadmap: nil)
        #expect(place.copyRoots == [canonicalPath(folder.root)])
        #expect(place.repository == canonicalPath(folder.root))
        #expect(place.plansByCopy.isEmpty)
        #expect(!place.hostsWaits)
    }
}
