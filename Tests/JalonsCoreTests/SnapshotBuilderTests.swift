import Foundation
import JalonsSnapshot
import PlanParsing
import Testing
@testable import JalonsCore

/// L'entrée de la publication, les instantanés et les attentes à publier : des fonctions pures, comparées à ce que la
/// frise et le menu rendent pour les mêmes valeurs. Dossier personnel, chemins, titres et sessions sont inventés.
@Suite struct SnapshotBuilderTests {
    private let home = "/maison-fictive/anna"
    private let now = Date(timeIntervalSince1970: 1_700_000_500.7)

    /// Un plan de la phase 2 avec des cases hors tâche (une faite, une à faire, une reportée), puis trois tâches.
    private let planWithLooseBoxes = """
    # Plan de la phase 2

    - [x] Case libre faite
    - [ ] Case libre à faire
    - [-] Case libre reportée

    ### Task 1: Préparer l'export
    - [x] Étape 1
    - [x] Étape 2

    ### Task 2: Corriger l'extracteur
    - [x] Étape 1
    - [ ] Étape 2

    ### Task 3: Rédiger la table
    - [ ] Étape 1
    """

    /// Le plan inventé des étapes avec vous et des passages (phase 2 des bancs) : une case hors tâche marquée avec son
    /// passage, trois tâches (les passages, les cas limites, une tâche faite), puis une autre zone hors tâche.
    private let planBancs = """
    - [ ] Hors tâche (Djoko) : avant les tâches
      - [x] Son passage

    ### Tâche 1 : les passages
    - [x] Étape 1 (Djoko) : faite, trois passages
      - [x] Passage 1
      - [ ] Passage 2
      - [-] Passage 3
    - [ ] Étape 2 : seul un passage porte la marque
      - [ ] Passage (Djoko) : marqué
    - [ ] Étape 3 (Djoko-cli) : pas une marque

    ### Tâche 2 : les cas limites
      - [ ] En retrait sans case avant elle
    - [ ] Étape (Djoko, présent) : passages tous reportés
      - [-] Passage A
      - [-] Passage B

    ### Tâche 3 : faite
    - [x] Étape (Djoko) : cochée

    ## Après les tâches
    - [ ] Autre zone (Djoko) : hors tâche
    """

    private func place(_ repository: String = "/depot/.git") -> WaitPlace {
        WaitPlace(repository: repository, copyRoots: ["/depot"], plansByCopy: [:])
    }

    private func failed(_ path: String, repository: String = "/depot/.git", watch: Bool = false) -> PublicationSource {
        PublicationSource(path: path, state: .failed(.specUnreadable(URL(fileURLWithPath: path))),
                          place: place(repository), watchUnavailable: watch)
    }

    /// Une feuille lue sur le disque, dans un dossier temporaire effacé aussitôt.
    private func loaded(plans: [String: String] = ["phase-2-inventaire.md": Samples.planPhase2],
                        readAt: Date? = nil, watch: Bool = false) throws -> PublicationSource {
        let folder = try FixtureFolder()
        defer { folder.remove() }
        let url = try folder.writeSpec(Samples.spec)
        for (name, text) in plans { try folder.writePlan(text, name: name) }
        guard case .loaded(var roadmap) = RoadmapLoader.load(specURL: url) else { throw CancellationError() }
        if let readAt { roadmap.readAt = readAt }
        return PublicationSource(path: "/depot/docs/superpowers/specs/2026-01-01-projet-design.md", state: .loaded(roadmap),
                                 place: place(), watchUnavailable: watch)
    }

    private func input(_ sources: [PublicationSource], waits: [String: [Wait]] = [:],
                       pointers: [String: WaitPointer] = [:], notices: [String] = [], complete: Bool = true) -> PublicationInput {
        PublicationInput(sources: sources, layout: WaitBoard.Layout(waits: waits, pointers: pointers),
                         sessionsNotices: notices, sessionsComplete: complete, now: now)
    }

    private func wait(_ id: String, turn: String? = "tour-1", kind: SessionWaitKind = .question("Une question ?"),
                      since: TimeInterval = 1_000, plan: URL? = nil, title: String = "Session") -> Wait {
        Wait(sessionID: id, sessionTitle: title, kind: kind, since: Date(timeIntervalSince1970: since), plan: plan, turn: turn)
    }

    /// Un indice qui manque fait échouer le test, au lieu de planter le processus.
    private func at<T>(_ items: [T], _ index: Int) throws -> T {
        try #require(items.indices.contains(index) ? items[index] : nil)
    }

    private func floored(_ date: Date) -> Date { Date(timeIntervalSince1970: date.timeIntervalSince1970.rounded(.down)) }

    /// Le camembert de l'iPhone suit la règle du Mac : la part tirée des étapes de l'instantané égale `ParsedTask.progress`
    /// (cochées sur à faire, reportées mises à part), à chaque remplissage (demande de Djoko, 06/12/2026). « Une sur
    /// dix » vient en tête : c'est la tâche suivante, et son étape suivante (`.next`) doit compter parmi les étapes à
    /// faire ; sur une tâche sans étape faite, 0/9 et 0/10 se confondraient.
    @Test func theSnapshotShareOfATaskIsTheMacShare() throws {
        let remplissages: [(titre: String, faites: Int, aFaire: Int, reportees: Int)] = [
            ("Une sur dix", 1, 10, 0), ("Aucune", 0, 10, 0), ("Neuf sur dix", 9, 10, 0), ("Toutes", 10, 10, 0),
            ("Une reportée", 5, 9, 1), ("Toute reportée", 0, 0, 2),
        ]
        let texte = remplissages.enumerated().map { rang, r in
            let cases = (0..<r.aFaire).map { $0 < r.faites ? "- [x] Étape \($0 + 1)" : "- [ ] Étape \($0 + 1)" }
                + (0..<r.reportees).map { "- [-] Reportée \($0 + 1)" }
            return (["### Tâche \(rang + 1): \(r.titre)"] + cases).joined(separator: "\n")
        }.joined(separator: "\n\n")
        let source = try loaded(plans: ["phase-2-inventaire.md": texte])
        let roadmap = try #require(source.state.roadmap)
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([source]), home: home).first)
        let partsDeLInstantane = try #require(try at(snapshot.phases, 1).plans.first).tasks.map(\.progress)
        let partsDuMac = try at(roadmap.phases, 1).tasks.map(\.task.progress)
        #expect(partsDuMac == [0.1, 0, 0.9, 1, 5.0 / 9.0, 0], "\(partsDuMac)")
        #expect(partsDeLInstantane == partsDuMac, "\(partsDeLInstantane) contre \(partsDuMac)")
    }

    /// L'instantané porte la marque et, pour un passage, le rang de son étape, case par case (D2), et le compte des étapes
    /// avec vous hors tâche (D1). Valeurs relevées le 15/12/2026 sur les vraies règles d'`AvecToi` (test jetable sur
    /// `main`) : la marque d'un passage remonte sur son étape, `(Djoko-cli)` n'en est pas une, une case en retrait sans
    /// case avant elle reste une étape.
    @Test func theSnapshotCarriesTheMarksAndThePassages() throws {
        let source = try loaded(plans: ["phase-2-bancs.md": planBancs])
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([source]), home: home).first)
        let plan = try #require(try at(snapshot.phases, 1).plans.first)
        #expect(plan.tasks.count == 3)
        #expect(plan.tasks.map { $0.steps.map(\.withYou) } == [
            [true, nil, nil, nil, true, nil, nil], [nil, true, nil, nil], [true],
        ])
        #expect(plan.tasks.map { $0.steps.map(\.passageOf) } == [
            [nil, 0, 0, 0, nil, 4, nil], [nil, nil, 1, 1], [nil],
        ])
        #expect(plan.looseWithYou == 2)
    }

    /// Garde verte dès le départ, prouvée par les mutations M1 et M3 : un plan sans marque ni passage publie le même JSON
    /// qu'avant, sans aucune des nouvelles clés, et sans compte hors tâche (nil, pas 0).
    @Test func aPlanWithoutMarksPublishesTheSameJson() throws {
        let source = try loaded()
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([source]), home: home).first)
        let text = String(decoding: try snapshot.encoded(), as: UTF8.self)
        for key in ["withYou", "passageOf", "looseWithYou"] {
            #expect(!text.contains("\"\(key)\""), "clé \(key) publiée")
        }
        #expect(try #require(try at(snapshot.phases, 1).plans.first).looseWithYou == nil)
    }

    /// L'iPhone relit dans l'instantané ce que le Mac calcule sur le plan : par tâche, le compte avec vous ; par groupe, le
    /// « k/n », le dépli d'office et le passage qui porte le glyphe « étape suivante » ; par phase, le compte (cases hors
    /// tâche comprises). Comparé groupe par groupe, comme `TimelineView` les dessine.
    private func expectSameBancs(_ mac: Phase, in roadmap: Roadmap, _ published: PhaseSnapshot) throws {
        let highlighted = Presentation.highlightedTask(mac, in: roadmap)
        let macTasks = try #require(mac.plans.first).tasks
        let tasks = try #require(published.plans.first).tasks
        #expect(tasks.count == macTasks.count)
        for (macTask, task) in zip(macTasks, tasks) {
            #expect(task.resteAvecVous == AvecToi.remaining(in: macTask), "\(task.label)")
            let nextLine = highlighted?.task.line == macTask.line ? macTask.nextStep?.line : nil
            let macGroups = AvecToi.groups(of: macTask.steps)
            #expect(task.groupes.count == macGroups.count, "\(task.label) : \(task.groupes.count) groupes")
            for (macGroup, groupe) in zip(macGroups, task.groupes) {
                let compte = task.comptePassages(groupe)
                #expect(compte.faits == macGroup.checkedPassages && compte.comptes == macGroup.totalPassages,
                        "\(task.label) : \(compte) contre \(macGroup.checkedPassages)/\(macGroup.totalPassages)")
                let unfolds = Presentation.passagesUnfoldByDefault(macGroup, nextLine: nextLine)
                #expect(task.passagesDepliesParDefaut(groupe) == unfolds, "\(task.label)")
                let macNext = (unfolds ? Presentation.nextPassageLine(in: macGroup) : nil)
                    .flatMap { line in macGroup.passages.first { $0.line == line } }.map(Wording.stepLabel)
                let next = task.passageSuivant(groupe)
                    .flatMap { task.steps.indices.contains($0) ? task.steps[$0].label : nil }
                #expect(next == macNext, "\(task.label) : \(next ?? "-") contre \(macNext ?? "-")")
            }
        }
        #expect(published.resteAvecVous == AvecToi.remaining(in: mac))
    }

    /// La parité du compte, du « k/n », du dépli et du passage suivant sur `planBancs` en phase 2. Le Mac d'abord, en
    /// valeurs écrites, relevées le 15/12/2026 par un test jetable lancé sur `main` (8974406) avec les vraies règles.
    @Test func theSnapshotBancsAreTheMacBancs() throws {
        let source = try loaded(plans: ["phase-2-bancs.md": planBancs])
        let roadmap = try #require(source.state.roadmap)
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([source]), home: home).first)
        let mac = try at(roadmap.phases, 1)
        let macTasks = try #require(mac.plans.first).tasks
        #expect(macTasks.map { AvecToi.remaining(in: $0) } == [1, 1, 0])
        #expect(AvecToi.remaining(in: mac) == 4)
        let highlighted = try #require(Presentation.highlightedTask(mac, in: roadmap))
        let first = try at(macTasks, 0)
        #expect(highlighted.task.line == first.line)
        let firstGroups = AvecToi.groups(of: first.steps)
        #expect(firstGroups.map { Presentation.passagesUnfoldByDefault($0, nextLine: first.nextStep?.line) }
                == [true, false, false])
        let nextPassage = try #require(firstGroups.first.flatMap(Presentation.nextPassageLine(in:)))
        #expect(firstGroups.first?.passages.first { $0.line == nextPassage }.map(Wording.stepLabel) == "Passage 2")
        try expectSameBancs(mac, in: roadmap, try at(snapshot.phases, 1))
    }

    /// Le même plan dans la phase 1, cochée : rien sur la ligne de la phase, et ses tâches gardent leur compte.
    @Test func theCheckedPhaseBancsAreTheMacBancs() throws {
        let source = try loaded(plans: ["phase-1-bancs.md": planBancs])
        let roadmap = try #require(source.state.roadmap)
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([source]), home: home).first)
        let mac = try at(roadmap.phases, 0)
        #expect(mac.isChecked)
        #expect(AvecToi.remaining(in: mac) == 0)
        #expect(try #require(mac.plans.first).tasks.map { AvecToi.remaining(in: $0) } == [1, 1, 0])
        let published = try at(snapshot.phases, 0)
        #expect(published.state == .done)
        #expect(published.resteAvecVous == 0)
        #expect(try #require(published.plans.first).tasks.map(\.resteAvecVous) == [1, 1, 0])
        try expectSameBancs(mac, in: roadmap, published)
    }

    @Test func aLoadedRoadmapCarriesWhatTheTimelineShows() throws {
        let source = try loaded(plans: ["phase-2-inventaire.md": planWithLooseBoxes])
        let roadmap = try #require(source.state.roadmap)
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([source]), home: home).first)

        #expect(snapshot.format == RoadmapSnapshot.currentFormat)
        #expect(snapshot.key == source.path)
        #expect(snapshot.rank == 0)
        #expect(snapshot.title == roadmap.title)
        #expect(snapshot.specName == "2026-01-01-projet-design.md")
        #expect(snapshot.computedAt == floored(roadmap.readAt))
        #expect(snapshot.failure == nil)
        #expect(snapshot.progress == roadmap.progress)
        #expect(snapshot.summary == Presentation.roadmapSummary(source.state))
        #expect(snapshot.summary == "Phase 2 · 57\u{202F}%")
        #expect(snapshot.headline == Wording.phasesDone(1, of: 3))
        #expect(snapshot.headline == "1 phase terminée sur 3")
        #expect(snapshot.warnings == Presentation.warnings(roadmap))
        #expect(snapshot.sessions == .read)

        #expect(snapshot.phases.map(\.number) == [1, 2, 3])
        #expect(snapshot.phases.map(\.title) == ["Socle", "Inventaire", "Noms"])
        #expect(snapshot.phases.map(\.state) == [.done, .current, .upcoming])
        for (index, phase) in roadmap.phases.enumerated() {
            let published = snapshot.phases[index]
            let subtitle = Presentation.phaseSubtitle(phase, in: roadmap)
            #expect(published.subtitle == subtitle.text)
            #expect(published.subtitleIsWarning == subtitle.isWarning)
            #expect(published.progress == phase.progress)
            #expect(published.unreadablePlans == phase.unreadablePlans.map(\.lastPathComponent))
        }
        #expect(try at(snapshot.phases, 0).subtitle == "Terminée")
        #expect(try at(snapshot.phases, 2).subtitle == "Plan à écrire")
        #expect(try at(snapshot.phases, 2).plans.isEmpty)

        // Les cases hors tâche sont comptées au plan : 3 faites ou à faire de tâches + 2 hors tâche, 1 reportée.
        let plan = try #require(try at(snapshot.phases, 1).plans.first)
        #expect(plan.name == "phase-2-inventaire.md")
        #expect(plan.title == "Plan de la phase 2")
        #expect(plan.copyName == nil)
        #expect(plan.checked == 4)
        #expect(plan.total == 7)
        #expect(plan.deferred == 1)

        let parsed = roadmap.phases[1].plans[0].tasks
        #expect(plan.tasks.map(\.label) == parsed.map { Wording.taskLabel($0) })
        #expect(plan.tasks.map(\.count) == ["2/2", "1/2", "0/1"])
        #expect(plan.tasks.map(\.state) == [.done, .inProgress, .todo])
        #expect(plan.tasks.map(\.steps.count) == [2, 2, 1])
        #expect(try at(plan.tasks, 1).steps.map(\.label) == parsed[1].steps.map { Wording.stepLabel($0) })
        #expect(try at(plan.tasks, 0).steps.map(\.state) == [.done, .done])
    }

    @Test func everyPhaseInProgressIsPublishedSoAndTheSummaryKeepsTheCurrentOne() throws {
        // Samples.spec : la phase 1 cochée, la phase 2 courante (3 cases sur 5), la phase 3 entamée (1 case sur 4).
        let source = try loaded(plans: ["phase-2-inventaire.md": Samples.planPhase2,
                                        "phase-3-noms.md": "### Task 1: Noms\n- [x] a\n- [ ] b\n- [ ] c\n- [ ] d\n"])
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([source]), home: home).first)
        // Plusieurs phases `current` : le format reste 1 (`RoadmapSnapshotTests.currentFormatIsOne` le garde), car une app
        // de l'iPhone qui précède la règle dessine déjà chaque phase `current` en cours.
        #expect(snapshot.phases.map(\.state) == [.done, .current, .current])
        #expect(snapshot.phases.map(\.progress) == [1, 0.6, 0.25])
        // Le résumé et la ligne des phases suivent toujours la courante, la première phase non cochée.
        #expect(snapshot.summary == "Phase 2 · 60\u{202F}%")
        #expect(snapshot.headline == "1 phase terminée sur 3")
    }

    @Test func theNextTaskAndOnlyItsNextStepAreMarked() throws {
        let source = try loaded(plans: ["phase-2-inventaire.md": planWithLooseBoxes])
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([source]), home: home).first)
        let tasks = snapshot.phases.flatMap(\.plans).flatMap(\.tasks)
        #expect(tasks.filter(\.isNext).map(\.label) == ["Tâche 2 : Corriger l'extracteur"])
        let marked = tasks.flatMap { task in task.steps.filter { $0.state == .next } }
        #expect(marked.count == 1)
        let next = try #require(tasks.first { $0.isNext })
        #expect(next.steps.map(\.state) == [.done, .next])
        #expect(try at(tasks, 2).steps.map(\.state) == [.todo])
    }

    @Test func aTaskWhoseStepsAreAllDeferredIsDeferred() throws {
        let plan = """
        # Plan

        ### Task 1: Reportée
        - [-] Étape 1
        - [-] Étape 2

        ### Task 2: Restante
        - [ ] Étape 1
        """
        let source = try loaded(plans: ["phase-2-inventaire.md": plan])
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([source]), home: home).first)
        let tasks = try #require(try at(snapshot.phases, 1).plans.first).tasks
        let first = try at(tasks, 0)
        let second = try at(tasks, 1)
        #expect(first.state == .deferred)
        #expect(first.count == "2 reportées")
        #expect(first.steps.map(\.state) == [.deferred, .deferred])
        #expect(!first.isNext)
        #expect(second.state == .todo)
        #expect(second.isNext)
    }

    @Test func aFailedRoadmapIsPublishedAsAFailureWithItsWaits() throws {
        let path = "/depot/docs/superpowers/specs/fiche-absente.md"
        let source = failed(path)
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([source], waits: [path: [wait("local_a")]]), home: home).first)
        #expect(snapshot.failure == Wording.failure(.specUnreadable(URL(fileURLWithPath: path))))
        #expect(snapshot.title == "fiche-absente.md")
        #expect(snapshot.specName == "fiche-absente.md")
        #expect(snapshot.phases.isEmpty)
        #expect(snapshot.headline == nil)
        #expect(snapshot.progress == 0)
        #expect(snapshot.summary == "illisible")
        #expect(snapshot.computedAt == floored(now))
        #expect(snapshot.waits.map(\.id) == ["attente-local_a-tour-1"])
    }

    @Test func rankFollowsTheMenuOrder() throws {
        let sources = ["/depot/a.md", "/depot/b.md", "/depot/c.md"].map { failed($0) }
        #expect(SnapshotBuilder.roadmaps(input(sources), home: home).map(\.rank) == [0, 1, 2])

        var followed = FollowedRoadmaps()
        for path in ["/depot/a.md", "/depot/b.md", "/depot/c.md"] { followed.add(path) }
        #expect(followed.menuOrder == ["/depot/a.md", "/depot/b.md", "/depot/c.md"])
        followed.setPrimary("/depot/b.md")
        #expect(followed.menuOrder == ["/depot/b.md", "/depot/a.md", "/depot/c.md"])
        #expect(FollowedRoadmaps().menuOrder.isEmpty)
        // Les sources rangées dans l'ordre du menu portent les rangs dans cet ordre.
        let ordered = followed.menuOrder.map { failed($0) }
        let snapshots = SnapshotBuilder.roadmaps(input(ordered), home: home)
        #expect(snapshots.map(\.specName) == ["b.md", "a.md", "c.md"])
        #expect(snapshots.map(\.rank) == [0, 1, 2])
    }

    @Test func keysAreRelativeToHomeAndNothingCarriesTheHomePath() throws {
        let inside = home + "/Dev/projet/docs/superpowers/specs/2026-01-01-essai-design.md"
        let outside = "/ailleurs/projet/spec.md"
        let neighbour = home + "X/Dev/spec.md"
        #expect(SnapshotBuilder.relativeKey(inside, home: home) == "~/Dev/projet/docs/superpowers/specs/2026-01-01-essai-design.md")
        #expect(SnapshotBuilder.relativeKey(outside, home: home) == outside)
        #expect(SnapshotBuilder.relativeKey(neighbour, home: home) == neighbour)

        let sources = [failed(inside), failed(outside), failed(neighbour)]
        let pointer = WaitPointer(homeKey: inside, waits: [wait("local_p")])
        let all = input(sources, waits: [inside: [wait("local_a")]], pointers: [outside: pointer])
        let snapshots = SnapshotBuilder.roadmaps(all, home: home)
        #expect(snapshots.map(\.key) == [SnapshotBuilder.relativeKey(inside, home: home), outside, neighbour])
        #expect(try at(snapshots, 1).pointer?.homeKey == "~/Dev/projet/docs/superpowers/specs/2026-01-01-essai-design.md")
        for snapshot in snapshots {
            let text = String(decoding: try snapshot.encoded(), as: UTF8.self)
            // Le dossier voisin garde son chemin, qui commence par les mêmes lettres : on cherche le dossier suivi de `/`.
            #expect(!text.contains(home + "/"))
        }
        let entries = SnapshotBuilder.waits(all, home: home)
        #expect(entries.map(\.homeKey) == ["~/Dev/projet/docs/superpowers/specs/2026-01-01-essai-design.md"])
    }

    @Test func datesAreFlooredToTheSecond() throws {
        let readAt = Date(timeIntervalSince1970: 1_700_000_100.4)
        let source = try loaded(readAt: readAt)
        let late = wait("local_a", since: 1_700_000_000.9)
        let all = input([source], waits: [source.path: [late]])
        let snapshot = try #require(SnapshotBuilder.roadmaps(all, home: home).first)
        #expect(snapshot.computedAt == Date(timeIntervalSince1970: 1_700_000_100))
        #expect(snapshot.waits.first?.since == Date(timeIntervalSince1970: 1_700_000_000))
        #expect(SnapshotBuilder.waits(all, home: home).first?.since == Date(timeIntervalSince1970: 1_700_000_000))
        // `.iso8601` tronque les fractions : l'aller-retour reste égal parce que les dates sont déjà entières.
        let decoded = RoadmapSnapshot.decode(try snapshot.encoded(), recordFormat: RoadmapSnapshot.currentFormat)
        #expect(decoded == .success(snapshot))
    }

    @Test func waitsGoOnTheirPlanOrInTheHeaderAndPointersAreCarried() throws {
        var source = try loaded()
        let roadmap = try #require(source.state.roadmap)
        let planURL = try #require(roadmap.phases[1].plans.first).url
        let other = failed("/autre/depot/spec.md", repository: "/autre/.git")
        source.path = "/depot/spec.md"
        let onPlan = wait("local_plan", plan: planURL)
        let onHeader = wait("local_header", since: 2_000)
        let question = wait("local_q", since: 3_000)
        let review = wait("local_r", kind: .review, since: 4_000, title: "Revue")
        let pointer = WaitPointer(homeKey: source.path, waits: [question, review])
        let all = input([source, other], waits: [source.path: [onPlan, onHeader]], pointers: [other.path: pointer])
        let snapshots = SnapshotBuilder.roadmaps(all, home: home)

        let published = try at(snapshots, 0)
        #expect(try at(try at(published.phases, 1).plans, 0).waits.map(\.id) == ["attente-local_plan-tour-1"])
        #expect(try at(published.phases, 0).plans.allSatisfy { $0.waits.isEmpty })
        #expect(published.waits.map(\.id) == ["attente-local_header-tour-1"])
        let header = try #require(published.waits.first)
        #expect(header.kind == .question)
        #expect(header.detail == Presentation.waitDetail(onHeader))
        #expect(header.sessionTitle == "Session")
        #expect(published.pointer == nil)

        let carried = try #require(try at(snapshots, 1).pointer)
        #expect(carried == WaitPointerSnapshot(homeKey: source.path, text: Presentation.waitPointerText(count: 2, homeTitle: roadmap.title),
                                               kind: .question, count: 2))
        // Que des relectures : le renvoi est une relecture.
        let reviewOnly = input([source, other], pointers: [other.path: WaitPointer(homeKey: source.path, waits: [review])])
        #expect(try at(SnapshotBuilder.roadmaps(reviewOnly, home: home), 1).pointer?.kind == .review)
    }

    @Test func incompleteSessionsAreSaidInEverySnapshot() throws {
        let sources = [failed("/depot/a.md"), failed("/depot/b.md")]
        let incomplete = SnapshotBuilder.roadmaps(input(sources, notices: ["Avis un", "Avis deux"], complete: false), home: home)
        #expect(incomplete.map(\.sessions) == [.incomplete, .incomplete])
        #expect(incomplete.map(\.notices) == [["Avis un", "Avis deux"], ["Avis un", "Avis deux"]])
        let complete = SnapshotBuilder.roadmaps(input(sources), home: home)
        #expect(complete.map(\.sessions) == [.read, .read])
        #expect(complete.allSatisfy { $0.notices.isEmpty })
    }

    @Test func oneWaitEntryPerWaitPreciseHomeFirst() throws {
        let a = failed("/depot-a/spec.md", repository: "/depot-a/.git")
        let b = failed("/depot-b/spec.md", repository: "/depot-b/.git")
        let c = failed("/depot-b/autre.md", repository: "/depot-b/.git")
        let plan = URL(fileURLWithPath: "/depot-b/.superpowers/wt/docs/superpowers/plans/phase-1-x.md")
        let precise = wait("local_precis", since: 1_000, plan: plan)
        let header = wait("local_entete", since: 2_000)
        let all = input([a, b, c], waits: [a.path: [wait("local_precis", since: 1_000), header],
                                           b.path: [precise],
                                           c.path: [header]])
        let entries = SnapshotBuilder.waits(all, home: home)
        #expect(entries.map(\.id) == ["attente-local_precis-tour-1", "attente-local_entete-tour-1"])
        #expect(entries.map(\.homeKey) == [b.path, a.path])
        #expect(entries.map(\.homeTitle) == ["spec.md", "spec.md"])
        #expect(entries.map(\.kind) == [.question, .question])
    }

    @Test func aReviewWaitIsPublishedWithTheSessionTitle() throws {
        let source = failed("/depot/spec.md")
        let review = wait("local_r", kind: .review, title: "Relire le lot trois")
        let entries = SnapshotBuilder.waits(input([source], waits: [source.path: [review]]), home: home)
        #expect(entries.count == 1)
        let entry = try at(entries, 0)
        #expect(entry.kind == .review)
        #expect(entry.detail == "Relire le lot trois")
        #expect(entry.detail == Presentation.waitDetail(review))
    }

    @Test func watchUnavailableAddsTheTimelineWarning() throws {
        let watched = try loaded(watch: true)
        let roadmap = try #require(watched.state.roadmap)
        let snapshot = try #require(SnapshotBuilder.roadmaps(input([watched]), home: home).first)
        #expect(snapshot.warnings == Presentation.warnings(roadmap) + [Wording.timelineWatchUnavailable])
        #expect(Wording.timelineWatchUnavailable == "Surveillance des fichiers indisponible : relecture chaque minute")
        #expect(Wording.sessionsWatchUnavailable == "Surveillance des sessions indisponible : relecture chaque minute")

        let failedWatched = try #require(SnapshotBuilder.roadmaps(input([failed("/depot/x.md", watch: true)]), home: home).first)
        #expect(failedWatched.warnings == [Wording.timelineWatchUnavailable])
        let quiet = try #require(SnapshotBuilder.roadmaps(input([failed("/depot/x.md")]), home: home).first)
        #expect(quiet.warnings.isEmpty)
    }

    @Test func theInputIsTheModelsLayout() throws {
        let sources = [failed("/depot/a.md"), failed("/autre/b.md", repository: "/autre/.git")]
        let records = [
            SessionRecord(id: "local_s1", title: "Session 1", folders: ["/depot/src"], isArchived: false, status: "blocked",
                          wait: .question("Une question ?"), since: Date(timeIntervalSince1970: 1_000), turn: "tour-x"),
            SessionRecord(id: "local_s2", title: "Session 2", folders: ["/rien"], isArchived: false, status: "blocked",
                          wait: .review, since: Date(timeIntervalSince1970: 2_000), turn: nil),
        ]
        let places = sources.map { (key: $0.path, place: $0.place) }
        let made = PublicationInput.make(sources: sources, sessions: SessionsSnapshot(records: records, problem: nil),
                                         sessionsWatchUnavailable: true, now: now)
        #expect(made.sources == sources)
        #expect(made.layout == WaitBoard.assign(records, to: places))
        #expect(made.layout.waits["/depot/a.md"]?.map(\.turn) == ["tour-x"])
        #expect(made.sessionsNotices == Presentation.sessionsNotices(problem: nil, watchUnavailable: true))
        #expect(made.sessionsNotices == ["Surveillance des sessions indisponible : relecture chaque minute"])
        #expect(made.sessionsComplete)
        #expect(made.now == now)

        let broken = PublicationInput.make(sources: sources, sessions: SessionsSnapshot(records: [], problem: .directoryMissing),
                                           sessionsWatchUnavailable: false, now: now)
        #expect(!broken.sessionsComplete)
        #expect(broken.sessionsNotices == [Presentation.sessionsWarning(.directoryMissing)])
    }

    @Test func theSnapshotStatesArePublicAndUnchanged() {
        // Une tâche dont toutes les cases sont reportées a le statut `.done` : l'instantané la dit « reportée ».
        #expect(SnapshotBuilder.taskState(total: 0, deferred: 2, status: .done) == .deferred)
        #expect(SnapshotBuilder.taskState(total: 3, deferred: 1, status: .done) == .done)
        #expect(SnapshotBuilder.taskState(total: 0, deferred: 0, status: .done) == .done)
        #expect(SnapshotBuilder.taskState(total: 3, deferred: 0, status: .inProgress) == .inProgress)
        #expect(SnapshotBuilder.taskState(total: 3, deferred: 0, status: .todo) == .todo)

        #expect(SnapshotBuilder.stepState(isChecked: true, isDeferred: false, isNext: false) == .done)
        #expect(SnapshotBuilder.stepState(isChecked: false, isDeferred: true, isNext: false) == .deferred)
        #expect(SnapshotBuilder.stepState(isChecked: false, isDeferred: false, isNext: true) == .next)
        #expect(SnapshotBuilder.stepState(isChecked: false, isDeferred: false, isNext: false) == .todo)

        #expect(SnapshotBuilder.phaseState(.done) == .done)
        #expect(SnapshotBuilder.phaseState(.current) == .current)
        #expect(SnapshotBuilder.phaseState(.upcoming) == .upcoming)
    }
}
