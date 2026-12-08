import Foundation
import Testing
@testable import JalonsCore

/// Une attente va à la frise de la spec pour laquelle sa session travaille (règle validée par Djoko le 07/12/2026) : le
/// plan précis de la copie où elle travaille, comme avant ; sinon la spec à feuille de route que cite son brief, ou que
/// cite le brief de sa mère (puis de la mère de sa mère) ; une spec que Jalons ne suit pas ne montre ses attentes nulle
/// part ; sans spec nommée, comme avant. Le tout dépôt par dépôt.
@Suite struct WaitBoardSpecsTests {
    private let specA = "2026-12-07-a-design.md"
    private let specB = "2026-12-07-b-design.md"
    private let specC = "2026-12-07-c-design.md"
    private let planB = URL(fileURLWithPath: "/r/.superpowers/wt-b/docs/superpowers/plans/2026-12-08-b-phase-1-z.md")

    private var signatureA: SpecSignature { SpecSignature(specName: specA, planNames: ["2026-12-08-a-phase-1-x.md"]) }
    private var signatureB: SpecSignature { SpecSignature(specName: specB, planNames: ["2026-12-08-b-phase-1-z.md"]) }
    /// Une spec du même dossier, à feuille de route, que Jalons ne suit pas.
    private var signatureC: SpecSignature { SpecSignature(specName: specC, planNames: ["2026-12-08-c-phase-1-y.md"]) }

    private func place(_ own: SpecSignature, siblings: [SpecSignature], plansInB: Bool = false) -> WaitPlace {
        WaitPlace(repository: "/r/.git", copyRoots: ["/r", "/r/.superpowers/wt-b"],
                  plansByCopy: plansInB ? ["/r/.superpowers/wt-b": [planB]] : [:], spec: own, siblings: siblings)
    }

    /// Les deux feuilles suivies du dépôt, A d'abord dans le menu ; B lit un plan dans la copie `wt-b` si demandé.
    private func places(plansInB: Bool = false) -> [(key: String, place: WaitPlace)] {
        [("a", place(signatureA, siblings: [signatureB, signatureC])),
         ("b", place(signatureB, siblings: [signatureA, signatureC], plansInB: plansInB))]
    }

    private func session(_ id: String = "local_s", folders: [String] = ["/r"], cites: Set<String>? = nil,
                         mother: String? = nil, waits: Bool = true, archived: Bool = false) -> SessionRecord {
        SessionRecord(id: id, title: "Session \(id)", folders: folders, isArchived: archived,
                      status: waits ? "blocked" : "completed", wait: waits ? .question("Une question ?") : nil,
                      since: Date(timeIntervalSince1970: 1_000), turn: "tour", mother: mother, citations: cites)
    }

    private func outcomes(_ session: SessionRecord, family: [SessionRecord] = [],
                          places: [(key: String, place: WaitPlace)]? = nil) -> [String: WaitOutcome] {
        let byID = Dictionary(uniqueKeysWithValues: ([session] + family).map { ($0.id, $0) })
        return WaitBoard.outcomes(of: session, in: places ?? self.places(), sessions: byID)
    }

    private func shownPlan(_ outcome: WaitOutcome?) -> URL?? {
        if case .shown(let wait) = outcome { return .some(wait.plan) }
        return nil
    }

    @Test func aSessionCitingTheSecondSpecWaitsOnItsRoadmap() {
        let result = outcomes(session(cites: [specB]))
        #expect(shownPlan(result["b"]) == .some(nil))
        #expect(result["a"] == .forAnotherSpec(specB))
    }

    @Test func citingAPlanOfASpecNamesThatSpec() {
        let result = outcomes(session(cites: ["2026-12-08-b-phase-1-z.md", "README.md"]))
        #expect(shownPlan(result["b"]) == .some(nil))
        #expect(result["a"] == .forAnotherSpec(specB))
    }

    /// Une session lancée pour une spec que Jalons ne suit pas n'attend sur aucune frise, sans renvoi.
    @Test func aSessionOfAnUnfollowedSpecWaitsNowhere() {
        let result = outcomes(session(cites: [specC]))
        #expect(result["a"] == .forAnotherSpec(specC))
        #expect(result["b"] == .forAnotherSpec(specC))
        let layout = WaitBoard.assign([session(cites: [specC])], to: places())
        #expect(layout.waits.isEmpty)
        #expect(layout.pointers.isEmpty)
    }

    @Test func withoutACitationTheMotherNamesTheSpec() {
        let result = outcomes(session(cites: [], mother: "local_mere"), family: [session("local_mere", cites: [specB], waits: false)])
        #expect(shownPlan(result["b"]) == .some(nil))
        #expect(result["a"] == .forAnotherSpec(specB))
    }

    @Test func theChainGoesUpToTheGrandmother() {
        let family = [session("local_mere", cites: [], mother: "local_grand", waits: false),
                      session("local_grand", cites: [specB], waits: false, archived: true)]
        #expect(shownPlan(outcomes(session(mother: "local_mere"), family: family)["b"]) == .some(nil))
    }

    /// La session cite un vieux plan d'une spec sans feuille de route, qui n'est pas une frise ; sa mère
    /// cite la spec qu'elle sert.
    @Test func aCitationOfANonRoadmapPlanIsSkippedForTheMothers() {
        let result = outcomes(session(cites: ["2026-10-05-grange-ios.md"], mother: "local_mere"),
                              family: [session("local_mere", cites: [specC, "2026-10-05-grange-design.md"], waits: false)])
        #expect(result["a"] == .forAnotherSpec(specC))
        #expect(result["b"] == .forAnotherSpec(specC))
    }

    /// Deux specs citées ne départagent rien : la mère, puis comme avant.
    @Test func citingTwoSpecsFallsBackToTheRuleOfBefore() {
        let result = outcomes(session(cites: [specA, specB]))
        #expect(shownPlan(result["a"]) == .some(nil))
        #expect(result["b"] == .onAnotherRoadmap("a"))
    }

    @Test func aLoopOfMothersEndsAndFallsBackToTheRuleOfBefore() {
        let result = outcomes(session(mother: "local_mere"), family: [session("local_mere", mother: "local_s", waits: false)])
        #expect(shownPlan(result["a"]) == .some(nil))
        #expect(result["b"] == .onAnotherRoadmap("a"))
    }

    @Test func withoutCitationOrMotherTheRuleOfBeforeHolds() {
        let result = outcomes(session())
        #expect(shownPlan(result["a"]) == .some(nil))
        #expect(result["b"] == .onAnotherRoadmap("a"))
    }

    /// Le dossier d'abord : une session dans la copie d'un plan de B attend sur ce plan, quoi que cite son brief.
    @Test func thePlanCopyWinsOverTheCitation() {
        let result = outcomes(session(folders: ["/r/.superpowers/wt-b"], cites: [specA]), places: places(plansInB: true))
        #expect(shownPlan(result["b"]) == .some(planB))
        #expect(result["a"] == .onAPlanElsewhere)
    }

    /// Une mère qui travaille dans la copie d'un plan de B nomme B pour sa fille restée dans la copie principale.
    @Test func aMotherInAPlanCopyNamesItsSpec() {
        let result = outcomes(session(mother: "local_mere"),
                              family: [session("local_mere", folders: ["/r/.superpowers/wt-b"], waits: false)],
                              places: places(plansInB: true))
        #expect(shownPlan(result["b"]) == .some(nil))
        #expect(result["a"] == .forAnotherSpec(specB))
    }

    /// Un autre dépôt où la session est passée garde la règle d'avant : la spec citée ne vaut que dans son dépôt.
    @Test func anotherRepositoryKeepsTheRuleOfBefore() {
        let other = WaitPlace(repository: "/x/.git", copyRoots: ["/x"], plansByCopy: [:],
                              spec: SpecSignature(specName: "2026-01-01-x-design.md", planNames: []), siblings: [])
        let result = outcomes(session(folders: ["/r", "/x"], cites: [specB]), places: places() + [("x", other)])
        #expect(shownPlan(result["b"]) == .some(nil))
        #expect(result["a"] == .forAnotherSpec(specB))
        #expect(shownPlan(result["x"]) == .some(nil))
    }

    /// La même spec suivie dans deux copies du dépôt (constaté au banc le 08/12/2026 : une spec suivie dans une ancienne
    /// copie, cachée, et dans la copie principale, visible) : l'attente va à la feuille lue dans la copie où travaille la
    /// session, et l'autre feuille de cette spec y renvoie ; jamais une attente perdue sans renvoi.
    private func sameSpecInTwoCopies() -> [(key: String, place: WaitPlace)] {
        let old = WaitPlace(repository: "/r/.git", copyRoots: ["/r/.claude/worktrees/ancienne", "/r", "/r/.superpowers/wt-x"],
                            plansByCopy: [:], spec: signatureB, siblings: [signatureA])
        let main = WaitPlace(repository: "/r/.git", copyRoots: ["/r", "/r/.claude/worktrees/ancienne", "/r/.superpowers/wt-x"],
                             plansByCopy: [:], spec: signatureB, siblings: [signatureA])
        return [("ancienne", old), ("principale", main)]
    }

    @Test func aSpecFollowedInTwoCopiesShowsTheWaitWhereTheSessionWorks() {
        let result = outcomes(session(folders: ["/r/docs"], cites: [specB]), places: sameSpecInTwoCopies())
        #expect(shownPlan(result["principale"]) == .some(nil))
        #expect(result["ancienne"] == .onAnotherRoadmap("principale"))
        let layout = WaitBoard.assign([session(folders: ["/r/docs"], cites: [specB])], to: sameSpecInTwoCopies())
        #expect(layout.pointers["ancienne"]?.homeKey == "principale")
    }

    @Test func aSpecFollowedInTwoCopiesFallsBackToTheFirstAndTheOtherPoints() {
        let result = outcomes(session(folders: ["/r/.superpowers/wt-x"], cites: [specB]), places: sameSpecInTwoCopies())
        #expect(shownPlan(result["ancienne"]) == .some(nil))
        #expect(result["principale"] == .onAnotherRoadmap("ancienne"))
    }

    /// Invariant (relecture finale du 08/12/2026) : chaque attente d'un renvoi est montrée sur la feuille que ce renvoi
    /// vise. Trois feuilles d'un dépôt, A dans la copie principale, B suivie dans une ancienne copie et dans la
    /// principale ; une session sans spec nommée, une qui cite B : deux cibles possibles pour la feuille ancienne.
    @Test func eachPointerAimsAtTheRoadmapThatShowsItsWaits() {
        let principale = ["/r", "/r/.claude/worktrees/ancienne"]
        let ancienne = ["/r/.claude/worktrees/ancienne", "/r"]
        let places: [(key: String, place: WaitPlace)] = [
            ("a-principale", WaitPlace(repository: "/r/.git", copyRoots: principale, plansByCopy: [:], spec: signatureA,
                                       siblings: [signatureB])),
            ("b-ancienne", WaitPlace(repository: "/r/.git", copyRoots: ancienne, plansByCopy: [:], spec: signatureB,
                                     siblings: [signatureA])),
            ("b-principale", WaitPlace(repository: "/r/.git", copyRoots: principale, plansByCopy: [:], spec: signatureB,
                                       siblings: [signatureA])),
        ]
        let layout = WaitBoard.assign([session("local_1", folders: ["/r/docs"]),
                                       session("local_2", folders: ["/r/docs"], cites: [specB])], to: places)
        #expect(!layout.pointers.isEmpty)
        for (key, pointer) in layout.pointers.sorted(by: { $0.key < $1.key }) {
            let shown = Set((layout.waits[pointer.homeKey] ?? []).map(\.sessionID))
            #expect(pointer.waits.allSatisfy { shown.contains($0.sessionID) },
                    "\(key) → \(pointer.homeKey) : \(pointer.waits.map(\.sessionID)) ; montrées là : \(shown.sorted())")
        }
    }

    /// Une spec à feuille de route née dans une autre copie, non suivie, que cite le brief d'une session qui travaille
    /// dans cette copie : nulle part, comme toute spec non suivie (relecture finale du 08/12/2026).
    @Test func anUnfollowedSpecBornInAnotherCopyWaitsNowhere() throws {
        let copies = try GitCopies()
        defer { copies.remove() }
        let spec = try copies.write("# A\n\n- [ ] Phase 1 : socle\n", to: "docs/superpowers/specs/" + specA, in: copies.main)
        let copy = try copies.addCopy("copie-n", branch: "n")
        try copies.write("# N\n\n- [ ] Phase 1 : socle\n", to: "docs/superpowers/specs/2026-12-09-n-design.md", in: copy)
        guard case .loaded(let roadmap) = RoadmapLoader.load(specURL: spec) else {
            Issue.record("la spec inventée doit se lire")
            return
        }
        let place = WaitPlace(specURL: spec, roadmap: roadmap)
        let folder = try #require(place.copyRoots.dropFirst().first, "\(place.copyRoots)")
        let result = WaitBoard.outcomes(of: session(folders: [folder], cites: ["2026-12-09-n-design.md"]), in: [("a", place)])
        #expect(result["a"] == .forAnotherSpec("2026-12-09-n-design.md"),
                "voisines \(roadmap.siblingRoadmaps.map(\.specName)) ; issue \(String(describing: result["a"]))")
    }

    @Test func aPlaceKnowsItsSpecAndTheOtherRoadmapsOfItsFolder() throws {
        let folder = try FixtureFolder()
        defer { folder.remove() }
        let spec = try folder.writeSpec("# A\n\n- [ ] Phase 1 : socle\n", name: specA)
        try folder.writeSpec("# C\n\n- [ ] Phase 1 : socle\n", name: specC)
        try folder.writePlan(Samples.planPhase2, name: "2026-12-08-a-phase-1-x.md")
        try folder.writePlan(Samples.planPhase2, name: "2026-12-08-c-phase-1-y.md")
        guard case .loaded(let roadmap) = RoadmapLoader.load(specURL: spec) else {
            Issue.record("la spec inventée doit se lire")
            return
        }
        let place = WaitPlace(specURL: spec, roadmap: roadmap)
        #expect(place.spec == signatureA)
        #expect(place.siblings == [signatureC])
        #expect(WaitPlace(specURL: spec, roadmap: nil).spec == nil)
    }
}
