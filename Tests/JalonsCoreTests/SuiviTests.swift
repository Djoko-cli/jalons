import Foundation
import JalonsSnapshot
import PlanParsing
import Testing
@testable import JalonsCore

/// Le suivi d'un plan par l'Activité : l'état calculé, ses libellés et la feuille retrouvée. Valeurs inventées.
@Suite struct SuiviCoreTests {
    private let maintenant = Date(timeIntervalSince1970: 1_796_750_116.9)

    private func tache(_ numero: Int, _ etat: TaskState, titre: String = "Titre", suivante: Bool = false) -> TaskSnapshot {
        TaskSnapshot(label: "Tâche \(numero) : \(titre)", state: etat, count: nil, isNext: suivante, steps: [])
    }

    private func attente(_ id: String, depuis: TimeInterval) -> WaitSnapshot {
        WaitSnapshot(id: id, kind: .question, detail: "Question ?", sessionTitle: "Session 1",
                     since: Date(timeIntervalSince1970: depuis))
    }

    private func plan(_ nom: String = "2026-12-08-phase-6a-essai.md", cochees: Int = 3, total: Int = 8, reportees: Int = 0,
                      taches: [TaskSnapshot] = [], attentes: [WaitSnapshot] = []) -> PlanSnapshot {
        PlanSnapshot(name: nom, title: "Plan inventé", copyName: nil, checked: cochees, total: total, deferred: reportees,
                     tasks: taches, waits: attentes)
    }

    private func feuille(_ plans: [PlanSnapshot], phase: Int = 6, echec: String? = nil, attentes: [WaitSnapshot] = [],
                         cle: String = "~/Dev/demo/spec.md", sessions: SessionsState = .read) -> RoadmapSnapshot {
        RoadmapSnapshot(
            format: 1, key: cle, rank: 0, title: "Feuille démo", specName: "spec.md", computedAt: maintenant,
            failure: echec, progress: 0.5, summary: "", headline: nil,
            phases: [PhaseSnapshot(number: phase, title: "Phase", state: .current, progress: 0.5, subtitle: "",
                                   subtitleIsWarning: false, plans: plans, unreadablePlans: [])],
            warnings: [], sessions: sessions, notices: [], waits: attentes, pointer: nil)
    }

    // MARK: - libellePlan

    @Test func thePlanLabelComesFromThePhaseTokenWithItsLetter() {
        #expect(Suivi.libellePlan("2026-12-08-jalons-iphone-phase-6a-activite-en-direct.md") == "6a")
        #expect(Suivi.libellePlan("phase_03b-essai.md") == "3b")
        #expect(Suivi.libellePlan("phase-6a.md") == "6a")
        #expect(Suivi.libellePlan("2026-12-08-phase-6-essai.md") == nil)
        #expect(Suivi.libellePlan("emphase-2b.md") == nil)
        #expect(Suivi.libellePlan("phase-6activite.md") == nil)
        #expect(Suivi.libellePlan("phase-2bis-essai.md") == nil)
        #expect(Suivi.libellePlan("phase-6A-essai.md") == nil)
        #expect(Suivi.libellePlan("phase-6a-essai.txt") == nil)
    }

    // MARK: - etat

    @Test func aFinishedPlanCountsAllItsTasks() {
        let taches = [tache(1, .done), tache(2, .todo), tache(3, .done)]  // la tâche 2, sans case, reste todo
        let etat = Suivi.etat(feuille([plan(cochees: 8, total: 8, taches: taches)]),
                              plan: "2026-12-08-phase-6a-essai.md", calculeLe: maintenant)
        #expect(etat.etape == .fini)
        #expect(etat.tache == 3)
        #expect(etat.taches == 3)
    }

    @Test func aPlanInProgressGivesItsCurrentTaskAmongItsTasks() {
        let taches = [tache(1, .done), tache(2, .done), tache(3, .inProgress, titre: "Brancher `Hue` sur **le pont**"),
                      tache(4, .todo)]
        let etat = Suivi.etat(feuille([plan(cochees: 5, total: 12, taches: taches)]),
                              plan: "2026-12-08-phase-6a-essai.md", calculeLe: maintenant)
        #expect(etat == EtatSuivi(etape: .enCours, phase: 6, plan: "a", tache: 3, taches: 4,
                                  titreTache: "Brancher Hue sur le pont", cochees: 5, cases: 12,
                                  calculeLe: 1_796_750_116.9))
    }

    /// La phase 2 de l'exemple : tâche faite, tâche en cours, tâche à faire. Celle que la frise met en avant est la 2.
    @Test func theCurrentTaskAgreesWithTheHighlightedOne() throws {
        let dossier = try FixtureFolder()
        defer { dossier.remove() }
        let spec = try dossier.writeSpec(Samples.spec)
        try dossier.writePlan(Samples.planPhase2, name: "phase-2-inventaire.md")
        guard case .loaded(let feuilleLue) = RoadmapLoader.load(specURL: spec) else { throw CancellationError() }
        let source = PublicationSource(path: "/depot/docs/superpowers/specs/2026-01-01-projet-design.md",
                                       state: .loaded(feuilleLue),
                                       place: WaitPlace(repository: "/depot/.git", copyRoots: ["/depot"], plansByCopy: [:]),
                                       watchUnavailable: false)
        let entree = PublicationInput(sources: [source], layout: WaitBoard.Layout(waits: [:], pointers: [:]),
                                      sessionsNotices: [], sessionsComplete: true, now: maintenant)
        let instantane = try #require(SnapshotBuilder.roadmaps(entree, home: "/maison-fictive/anna").first)
        let taches = instantane.phases.flatMap(\.plans).flatMap(\.tasks)
        let suivante = try #require(taches.firstIndex { $0.isNext })
        let etat = Suivi.etat(instantane, plan: "phase-2-inventaire.md", calculeLe: maintenant)
        #expect(etat.etape == .enCours)
        #expect(etat.phase == 2)
        #expect(etat.taches == 3)
        #expect(etat.tache == suivante + 1)
        #expect(etat.tache == 2)
        #expect(etat.titreTache == "Corriger l'extracteur")
    }

    @Test func deferredTasksAreSkippedForTheCurrentTask() {
        let taches = [tache(1, .done), tache(2, .deferred), tache(3, .todo)]
        let etat = Suivi.etat(feuille([plan(taches: taches)]), plan: "2026-12-08-phase-6a-essai.md", calculeLe: maintenant)
        #expect(etat.tache == 3)
        #expect(etat.taches == 3)
    }

    @Test func aPlanWhoseBoxesAreAllCheckedIsFinished() {
        let taches = [tache(1, .done), tache(2, .done)]
        let fini = Suivi.etat(feuille([plan(cochees: 8, total: 8, taches: taches)]),
                              plan: "2026-12-08-phase-6a-essai.md", calculeLe: maintenant)
        #expect(fini.etape == .fini)
        #expect(fini.tache == 2)
        #expect(fini.taches == 2)
        #expect(fini.cochees == 8 && fini.cases == 8)
        // Toutes les cases reportées : 0 sur 0 cochées, mais le plan n'est pas vide.
        let reporte = Suivi.etat(feuille([plan(cochees: 0, total: 0, reportees: 3)]),
                                 plan: "2026-12-08-phase-6a-essai.md", calculeLe: maintenant)
        #expect(reporte.etape == .fini)
        // Un plan sans aucune case n'est pas fini.
        let vide = Suivi.etat(feuille([plan(cochees: 0, total: 0)]), plan: "2026-12-08-phase-6a-essai.md",
                              calculeLe: maintenant)
        #expect(vide.etape == .enCours)
    }

    @Test func aPlanWithAWaitWaitsEvenWhenFinished() {
        let enCours = Suivi.etat(feuille([plan(attentes: [attente("a1", depuis: 100)])]),
                                 plan: "2026-12-08-phase-6a-essai.md", calculeLe: maintenant)
        #expect(enCours.etape == .attend)
        let fini = Suivi.etat(feuille([plan(cochees: 8, total: 8, attentes: [attente("a1", depuis: 100)])]),
                              plan: "2026-12-08-phase-6a-essai.md", calculeLe: maintenant)
        #expect(fini.etape == .attend)
    }

    @Test func aWaitOnTheSheetOrOnAnotherPlanDoesNotTouchTheFollow() {
        let autre = plan("2026-12-08-phase-6b-autre.md", attentes: [attente("a2", depuis: 100)])
        let instantane = feuille([plan(), autre], attentes: [attente("a3", depuis: 100)])
        let etat = Suivi.etat(instantane, plan: "2026-12-08-phase-6a-essai.md", calculeLe: maintenant)
        #expect(etat.etape == .enCours)
        #expect(Suivi.attenteDepuis(instantane, plan: "2026-12-08-phase-6a-essai.md") == nil)
    }

    @Test func theWaitAgeIsTheOldestWaitOfThePlan() {
        let instantane = feuille([plan(attentes: [attente("a1", depuis: 500), attente("a2", depuis: 200),
                                                  attente("a3", depuis: 900)])])
        #expect(Suivi.attenteDepuis(instantane, plan: "2026-12-08-phase-6a-essai.md")
                == Date(timeIntervalSince1970: 200))
        #expect(Suivi.attenteDepuis(nil, plan: "2026-12-08-phase-6a-essai.md") == nil)
        #expect(Suivi.attenteDepuis(instantane, plan: "absent.md") == nil)
    }

    @Test func aMissingPlanOrAFailedSnapshotIsUnfound() {
        let nom = "2026-12-08-phase-6a-essai.md"
        for instantane in [nil, feuille([plan()], echec: "Feuille illisible"), feuille([plan("autre.md")])] {
            #expect(Suivi.etat(instantane, plan: nom, calculeLe: maintenant).etape == .introuvable)
        }
    }

    @Test func aPlanWithoutTasksCountsItsBoxes() {
        let etat = Suivi.etat(feuille([plan("phase-6-sans-lettre.md", cochees: 12, total: 40)]),
                              plan: "phase-6-sans-lettre.md", calculeLe: maintenant)
        #expect(etat.etape == .enCours)
        #expect(etat.tache == 0 && etat.taches == 0)
        #expect(etat.plan == nil)
        #expect(etat.titreTache == "")
        #expect(etat.cochees == 12 && etat.cases == 40)
    }

    @Test func anIncompleteReadingOfTheSessionsChangesNothing() {
        let taches = [tache(1, .done), tache(2, .todo)]
        let lu = Suivi.etat(feuille([plan(taches: taches)], sessions: .read), plan: "2026-12-08-phase-6a-essai.md",
                            calculeLe: maintenant)
        let incomplet = Suivi.etat(feuille([plan(taches: taches)], sessions: .incomplete),
                                   plan: "2026-12-08-phase-6a-essai.md", calculeLe: maintenant)
        #expect(lu == incomplet)
        #expect(lu.etape == .enCours)
    }

    // MARK: - titre

    @Test func theTitleIsCutAtEightyCharacters() {
        let quatreVingts = String(repeating: "é", count: 80)
        #expect(Suivi.titre(quatreVingts) == quatreVingts)
        let coupe = Suivi.titre(String(repeating: "é", count: 81))
        #expect(coupe.count == 80)
        #expect(coupe.hasSuffix("…"))
        #expect(coupe == String(repeating: "é", count: 79) + "…")
    }

    @Test func theTitleIsCutAtTwoHundredFortyBytesOnAGraphemeBoundary() {
        let famille = "👨‍👩‍👧‍👦"  // un seul graphème de 25 octets
        let empile = "e" + String(repeating: "\u{0301}", count: 30)  // un graphème de 61 octets
        let entree = String(repeating: famille, count: 6) + empile + String(repeating: famille, count: 6)
        #expect(entree.count < 80)
        #expect(entree.utf8.count > 240)
        let coupe = Suivi.titre(entree)
        #expect(coupe.utf8.count <= 240)
        #expect(coupe.hasSuffix("…"))
        let corps = String(coupe.dropLast())
        // Aucun graphème n'est coupé : le corps est un préfixe de graphèmes de l'entrée.
        #expect(entree.hasPrefix(corps))
        #expect(corps.unicodeScalars.count == corps.count || corps.contains { $0.unicodeScalars.count > 1 })
        #expect(Array(entree).prefix(corps.count).map(String.init).joined() == corps)
        // Et il garde tout ce que la borne permet : le graphème suivant ne tenait plus.
        let suivant = String(Array(entree)[corps.count])
        #expect(corps.utf8.count + suivant.utf8.count + "…".utf8.count > 240)
        // Un texte court passe tel quel.
        #expect(Suivi.titre("Brancher le pont") == "Brancher le pont")
    }

    @Test func aCutTitleHasNoSpaceBeforeTheEllipsis() {
        let resultat = Suivi.titre(String(repeating: "a", count: 78) + " " + String(repeating: "b", count: 10))
        #expect(!resultat.contains(" …"))
        #expect(resultat.hasSuffix("…"))
        #expect(resultat.count <= 80)
        #expect(resultat.utf8.count <= 240)
    }

    // MARK: - ligne

    @Test func theLineSaysPhasePlanAndTask() {
        let base = EtatSuivi(etape: .enCours, phase: 6, plan: "a", tache: 5, taches: 9, titreTache: "T", cochees: 12,
                             cases: 40, calculeLe: 0)
        #expect(Suivi.ligne(base) == "Phase 6 · plan 6a · tâche 5 sur 9")
        var sansLettre = base
        sansLettre.plan = nil
        #expect(Suivi.ligne(sansLettre) == "Phase 6 · tâche 5 sur 9")
        var sansTache = base
        sansTache.tache = 0
        sansTache.taches = 0
        #expect(Suivi.ligne(sansTache) == "Phase 6 · plan 6a · 12 cases sur 40")
    }

    @Test func theBoxCountAgreesInNumber() {
        var etat = EtatSuivi(etape: .enCours, phase: 6, plan: "a", tache: 0, taches: 0, titreTache: "", cochees: 0,
                             cases: 40, calculeLe: 0)
        #expect(Suivi.ligne(etat) == "Phase 6 · plan 6a · 0 case sur 40")
        etat.cochees = 1
        #expect(Suivi.ligne(etat) == "Phase 6 · plan 6a · 1 case sur 40")
        etat.cochees = 2
        #expect(Suivi.ligne(etat) == "Phase 6 · plan 6a · 2 cases sur 40")
    }

    // MARK: - feuille

    @Test func theSheetIsFoundByItsRecordName() {
        let a = feuille([plan()], cle: "~/Dev/a/spec.md")
        let b = feuille([plan()], cle: "~/Dev/b/spec.md")
        let nom = RecordNaming.feuille(mac: "mac-fictif", key: "~/Dev/b/spec.md")
        #expect(Suivi.feuille(nom, parmi: [a, b], mac: "mac-fictif")?.key == "~/Dev/b/spec.md")
        #expect(Suivi.feuille(nom, parmi: [a, b], mac: "autre-mac") == nil)
        #expect(Suivi.feuille(nom, parmi: [], mac: "mac-fictif") == nil)
    }

    // MARK: - Wording.plainText

    @Test func plainTextStripsLinksBoldAndCode() {
        #expect(Wording.plainText("**Étape 2 :** lancer `swift test` et relire [la spec](../a.md)")
                == "Étape 2 : lancer swift test et relire la spec")
        #expect(Wording.plainText("  texte simple  ") == "texte simple")
        #expect(Wording.plainText("") == "")
    }
}
