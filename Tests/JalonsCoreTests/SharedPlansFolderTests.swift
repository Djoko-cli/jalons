import Foundation
import Testing
@testable import JalonsCore

/// Un dossier `plans/` partagé par plusieurs specs (retour de Djoko, 07/12/2026) : les plans des autres specs ne passent
/// plus pour « rattachés à aucune phase », ne sont plus comptés dans la phase de même numéro, et un plan sans sujet entre
/// deux feuilles de route est signalé « à rattacher ». Noms et textes inventés, sur le modèle des dépôts relevés.
@Suite struct SharedPlansFolderTests {
    private let followed = "2026-12-07-atelier-bois-design.md"
    private let otherRoadmap = "2026-12-07-serre-chaude-design.md"

    /// La spec suivie, une autre spec à feuille de route, et une vieille spec sans feuille de route.
    private func folderWithThreeSpecs() throws -> (FixtureFolder, URL) {
        let folder = try FixtureFolder()
        let spec = try folder.writeSpec("# Atelier bois\n\n- [ ] Phase 1 : mesures\n- [ ] Phase 2 : app\n", name: followed)
        try folder.writeSpec("# Serre chaude\n\n- [ ] Phase 1 : diagnostic\n", name: otherRoadmap)
        try folder.writeSpec("# Grange\n\nSans feuille de route.\n", name: "2026-10-05-grange-design.md")
        return (folder, spec)
    }

    private func loaded(_ spec: URL) -> Roadmap? {
        guard case .loaded(let roadmap) = RoadmapLoader.load(specURL: spec) else {
            Issue.record("la spec inventée doit se lire")
            return nil
        }
        return roadmap
    }

    private func names(_ urls: [URL]) -> [String] { urls.map(\.lastPathComponent) }

    @Test func thePlansOfTheOtherSpecsAreNeitherCountedNorReported() throws {
        let (folder, spec) = try folderWithThreeSpecs()
        defer { folder.remove() }
        try folder.writePlan(Samples.planPhase2, name: "2026-10-05-grange-ios.md")
        try folder.writePlan(Samples.planPhase2, name: "2026-10-05-grange-phase-2-boitier.md")
        try folder.writePlan(Samples.planPhase2, name: "2026-12-08-serre-chaude-phase-1-sonde.md")
        try folder.writePlan(Samples.planPhase2, name: "2026-12-08-atelier-bois-phase-1-mesures.md")
        let roadmap = try #require(loaded(spec))
        let phases = try #require(roadmap.phases.count == 2 ? roadmap.phases : nil)
        #expect(names(phases[0].plans.map(\.url)) == ["2026-12-08-atelier-bois-phase-1-mesures.md"])
        // Le plan « phase-2 » de la vieille spec n'est pas compté dans la phase 2 de la spec suivie.
        #expect(phases[1].plans.isEmpty)
        #expect(roadmap.unattachedPlans.isEmpty)
        #expect(roadmap.ambiguousPlans.isEmpty)
        #expect(!roadmap.hasWarnings)
    }

    @Test func aPlanOfTheFollowedSpecWithoutPhaseIsStillReported() throws {
        let (folder, spec) = try folderWithThreeSpecs()
        defer { folder.remove() }
        try folder.writePlan("# Notes", name: "2026-12-08-atelier-bois-notes.md")
        let roadmap = try #require(loaded(spec))
        #expect(names(roadmap.unattachedPlans) == ["2026-12-08-atelier-bois-notes.md"])
        #expect(roadmap.hasWarnings)
    }

    @Test func aPlanWithoutSubjectBetweenTwoRoadmapsIsToBeAttachedAndNotCounted() throws {
        let (folder, spec) = try folderWithThreeSpecs()
        defer { folder.remove() }
        try folder.writePlan(Samples.planPhase2, name: "2026-12-08-phase-2-app.md")
        let roadmap = try #require(loaded(spec))
        let phases = try #require(roadmap.phases.count == 2 ? roadmap.phases : nil)
        #expect(phases[1].plans.isEmpty)
        #expect(names(roadmap.ambiguousPlans) == ["2026-12-08-phase-2-app.md"])
        #expect(roadmap.unattachedPlans.isEmpty)
        #expect(roadmap.hasWarnings)
        #expect(Presentation.warnings(roadmap)
                == ["Plan à rattacher (plusieurs feuilles de route possibles) : 2026-12-08-phase-2-app.md"])
    }

    @Test func theOtherRoadmapsOfTheFolderAreKnownWithTheirPlans() throws {
        let (folder, spec) = try folderWithThreeSpecs()
        defer { folder.remove() }
        try folder.writePlan(Samples.planPhase2, name: "2026-10-05-grange-ios.md")
        try folder.writePlan(Samples.planPhase2, name: "2026-12-08-serre-chaude-phase-1-sonde.md")
        let roadmap = try #require(loaded(spec))
        // La vieille spec n'a pas de feuille de route : elle n'est pas une frise possible.
        #expect(roadmap.siblingRoadmaps
                == [SpecSignature(specName: otherRoadmap, planNames: ["2026-12-08-serre-chaude-phase-1-sonde.md"])])
    }

    @Test func theRoadmapKnowsTheNamesOfItsOwnPlans() throws {
        let (folder, spec) = try folderWithThreeSpecs()
        defer { folder.remove() }
        try folder.writePlan(Samples.planPhase2, name: "2026-12-08-atelier-bois-phase-1-mesures.md")
        try folder.writePlan("# Notes", name: "2026-12-08-atelier-bois-notes.md")
        try folder.writePlan(Samples.planPhase2, name: "2026-12-08-serre-chaude-phase-1-sonde.md")
        let roadmap = try #require(loaded(spec))
        #expect(roadmap.planNames == ["2026-12-08-atelier-bois-phase-1-mesures.md", "2026-12-08-atelier-bois-notes.md"])
    }

    /// Des specs de phase sans feuille de route à côté de la spec suivie ; ses plans nommés par leur
    /// phase restent les siens.
    @Test func phasePlansWithoutSubjectStayWithTheOnlyRoadmapOfTheFolder() throws {
        let folder = try FixtureFolder()
        defer { folder.remove() }
        let spec = try folder.writeSpec(Samples.spec, name: "2026-10-15-domaine-design.md")
        try folder.writeSpec("# Phase 2 : inventaire\n\nLe détail de la phase.\n", name: "2026-10-17-phase-2-inventaire-design.md")
        try folder.writePlan(Samples.planPhase2, name: "2026-10-17-phase-2-inventaire.md")
        let roadmap = try #require(loaded(spec))
        let phases = try #require(roadmap.phases.count == 3 ? roadmap.phases : nil)
        #expect(names(phases[1].plans.map(\.url)) == ["2026-10-17-phase-2-inventaire.md"])
        #expect(roadmap.siblingRoadmaps.isEmpty)
        #expect(!roadmap.hasWarnings)
    }

    /// Dans une autre copie de travail, un plan d'une autre spec ne rejoint pas la phase de même numéro ; un plan de la
    /// spec suivie la rejoint, comme avant.
    @Test func anotherCopyAddsOnlyThePlansOfTheFollowedSpec() throws {
        let copies = try GitCopies()
        defer { copies.remove() }
        let specs = "docs/superpowers/specs/"
        let plans = "docs/superpowers/plans/"
        let spec = try copies.write("# Atelier bois\n\n- [ ] Phase 1 : mesures\n- [ ] Phase 2 : app\n",
                                    to: specs + followed, in: copies.main)
        try copies.write("# Serre chaude\n\n- [ ] Phase 1 : diagnostic\n", to: specs + otherRoadmap, in: copies.main)
        let copy = try copies.addCopy("copie-a", branch: "a")
        try copies.write("# Serre chaude\n\n- [ ] Phase 1 : diagnostic\n", to: specs + otherRoadmap, in: copy)
        try copies.write(Samples.planPhase2, to: plans + "2026-12-08-serre-chaude-phase-1-sonde.md", in: copy)
        try copies.write(Samples.planPhase2, to: plans + "2026-12-08-atelier-bois-phase-2-app.md", in: copy)
        let roadmap = try #require(loaded(spec))
        let phases = try #require(roadmap.phases.count == 2 ? roadmap.phases : nil)
        #expect(phases[0].plans.isEmpty)
        #expect(names(phases[1].plans.map(\.url)) == ["2026-12-08-atelier-bois-phase-2-app.md"])
        #expect(phases[1].plans.first?.copyName == "a")
        #expect(!roadmap.hasWarnings)
    }

    /// Une spec née dans une autre copie y garde ses plans, même si la copie de la spec suivie ne la connaît pas encore.
    @Test func aSpecBornInAnotherCopyKeepsItsPlansThere() throws {
        let copies = try GitCopies()
        defer { copies.remove() }
        let spec = try copies.write("# Atelier bois\n\n- [ ] Phase 1 : mesures\n",
                                    to: "docs/superpowers/specs/" + followed, in: copies.main)
        let copy = try copies.addCopy("copie-b", branch: "b")
        try copies.write("# Nouvelle\n\n- [ ] Phase 1 : socle\n", to: "docs/superpowers/specs/2026-12-09-nouvelle-design.md",
                         in: copy)
        try copies.write(Samples.planPhase2, to: "docs/superpowers/plans/2026-12-09-phase-1-socle.md", in: copy)
        let roadmap = try #require(loaded(spec))
        let phases = try #require(roadmap.phases.count == 1 ? roadmap.phases : nil)
        // Dans sa copie, ce plan sans sujet a deux feuilles de route possibles : il n'est pas compté ici.
        #expect(phases[0].plans.isEmpty)
        #expect(!roadmap.hasWarnings)
    }
}
