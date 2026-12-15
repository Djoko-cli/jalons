import Foundation
import JalonsCore
import JalonsSnapshot
import Testing
@testable import JalonsLecture

@MainActor @Suite(.timeLimit(.minutes(1))) struct FriseTests {
    static let maintenant = Temoin.date(12, 4, 17, 5)
    static let publieLe = Temoin.date(12, 4, 16, 5)

    func frise(_ instantane: RoadmapSnapshot, mac: String = "MAC-1", publieLe: Date = FriseTests.publieLe,
               lien: Lien = .lu(FriseTests.maintenant), maintenant: Date = FriseTests.maintenant) -> Frise {
        Lecture.frise(instantane, mac: mac, publieLe: publieLe, lien: lien, maintenant: maintenant, fuseau: Temoin.fuseau)
    }

    // MARK: - Les pièces

    func etape(_ libelle: String = "Étape inventée", _ etat: StepState = .todo) -> StepSnapshot {
        StepSnapshot(label: libelle, state: etat)
    }

    func tache(_ libelle: String, _ etat: TaskState = .todo, suivante: Bool = false, compte: String? = nil,
               etapes: [StepSnapshot] = []) -> TaskSnapshot {
        TaskSnapshot(label: libelle, state: etat, count: compte, isNext: suivante, steps: etapes)
    }

    func plan(_ nom: String = "plan-1", titre: String = "Plan inventé", copie: String? = nil, taches: [TaskSnapshot] = [],
              attentes: [WaitSnapshot] = []) -> PlanSnapshot {
        PlanSnapshot(name: nom, title: titre, copyName: copie, checked: 1, total: 2, deferred: 0, tasks: taches, waits: attentes)
    }

    func phase(_ numero: Int, _ etat: PhaseState, plans: [PlanSnapshot] = [], illisibles: [String] = []) -> PhaseSnapshot {
        PhaseSnapshot(number: numero, title: "Phase \(numero) inventée", state: etat, progress: 0.5, subtitle: "sous-titre \(numero)",
                      subtitleIsWarning: numero == 2, plans: plans, unreadablePlans: illisibles)
    }

    func instantane(phases: [PhaseSnapshot] = [], avertissements: [String] = [], headline: String? = nil,
                    sessions: SessionsState = .read, avis: [String] = [], attentes: [WaitSnapshot] = [],
                    renvoi: WaitPointerSnapshot? = nil, echec: String? = nil) -> RoadmapSnapshot {
        var s = Temoin.instantane(failure: echec, phases: phases, sessions: sessions, attentes: attentes, renvoi: renvoi)
        s.headline = headline
        s.warnings = avertissements
        s.notices = avis
        return s
    }

    func premierePhase(_ frise: Frise) throws -> PhaseAffichee { try #require(frise.phases.first) }

    // MARK: - L'en-tête

    @Test func theHeaderSaysTheMacTexts() throws {
        var s = instantane(phases: [phase(1, .done), phase(2, .current)], headline: "1 phase terminée sur 2")
        s.title = "Titre du Mac"
        s.progress = 0.4
        s.summary = "2 tâches sur 5"
        let f = frise(s)
        #expect(f.titre == "Titre du Mac")
        #expect(f.resume == "2 tâches sur 5")
        #expect(f.lignePhases == "1 phase terminée sur 2")
        #expect(f.avancement == 0.4)
        #expect(!f.finie)
        #expect(f.phases.map(\.id) == [1, 2])

        let finie = frise(instantane(phases: [phase(1, .done), phase(2, .done)], headline: "Toutes les phases sont terminées"))
        #expect(finie.finie)
        #expect(finie.lignePhases == "Toutes les phases sont terminées")
        #expect(frise(instantane()).lignePhases == nil)
        #expect(!frise(instantane()).finie)
    }

    // MARK: - Les phases

    @Test func theCurrentPhaseAndWaitingPhasesAreUnfolded() {
        let attente = Temoin.attente("a")
        let f = frise(instantane(phases: [
            phase(1, .done, plans: [plan()]),
            phase(2, .current, plans: [plan()]),
            phase(3, .upcoming, plans: [plan(attentes: [attente])]),
            phase(4, .upcoming, plans: [plan()]),
        ]))
        #expect(f.phases.map(\.depliee) == [false, true, true, false])
        #expect(f.phases.map(\.etat) == [.done, .current, .upcoming, .upcoming])
        #expect(f.phases.map(\.sousTitre) == ["sous-titre 1", "sous-titre 2", "sous-titre 3", "sous-titre 4"])
        #expect(f.phases.map(\.sousTitreAvertit) == [false, true, false, false])
    }

    @Test func everyPhaseInProgressUnfolds() {
        // Le Mac publie « en cours » la courante et toute phase entamée après elle : chacune se déplie d'office.
        let f = frise(instantane(phases: [
            phase(1, .done, plans: [plan()]),
            phase(2, .current, plans: [plan()]),
            phase(3, .current, plans: [plan()]),
            phase(4, .upcoming, plans: [plan()]),
        ]))
        #expect(f.phases.map(\.depliee) == [false, true, true, false])
        #expect(f.phases.map(\.etat) == [.done, .current, .current, .upcoming])
    }

    @Test func aPlanTitleShowsWhenThePhaseHasSeveralPlansOrACopy() throws {
        let seul = frise(instantane(phases: [phase(1, .current, plans: [plan(taches: [tache("T")])])]))
        #expect(try premierePhase(seul).plans.map(\.montreTitre) == [false])

        let deux = frise(instantane(phases: [phase(1, .current, plans: [plan("p1", taches: [tache("T")]), plan("p2", taches: [tache("U")])])]))
        #expect(try premierePhase(deux).plans.map(\.montreTitre) == [true, true])

        let copie = frise(instantane(phases: [phase(1, .current, plans: [plan(copie: "copie-inventee", taches: [tache("T")])])]))
        let p = try #require(try premierePhase(copie).plans.first)
        #expect(p.montreTitre)
        #expect(p.copie == "copie-inventee")
        #expect(p.aideCopie == Wording.copyHelp("copie-inventee"))
        #expect(try #require(try premierePhase(seul).plans.first).aideCopie == nil)
    }

    @Test func aWaitingPlanWithoutTasksShowsItsTitle() throws {
        let attend = frise(instantane(phases: [phase(1, .current, plans: [plan(attentes: [Temoin.attente("a")])])]))
        #expect(try premierePhase(attend).plans.map(\.montreTitre) == [true])
        let muet = frise(instantane(phases: [phase(1, .current, plans: [plan()])]))
        #expect(try premierePhase(muet).plans.map(\.montreTitre) == [false])
    }

    /// m20 : le Mac ne montre le titre d'un plan sans tâche que s'il attend (`TimelineView.swift`, plans sans tâche) ;
    /// l'iPhone s'y aligne même dans une phase à plusieurs plans, copie ou non.
    @Test func aPlanWithoutTasksNorWaitsHidesItsTitleLikeTheMac() throws {
        let f = frise(instantane(phases: [phase(1, .current, plans: [
            plan("p1", titre: "Avec tâche", taches: [tache("T")]),
            plan("p2", titre: "Muet"),
            plan("p3", titre: "Muet en copie", copie: "copie-inventee"),
            plan("p4", titre: "Attend", attentes: [Temoin.attente("a")]),
        ])]))
        #expect(try premierePhase(f).plans.map(\.montreTitre) == [true, false, false, true])
    }

    /// m23 : le titre et l'avancement d'une phase sont ceux de la phase du Mac, pas de la feuille.
    @Test func aPhaseCarriesItsOwnTitleAndProgress() throws {
        var s = instantane(phases: [phase(1, .done), phase(2, .current)])
        s.progress = 0.9
        let f = frise(s)
        #expect(f.phases.map(\.titre) == ["Phase 1 inventée", "Phase 2 inventée"])
        #expect(f.phases.map(\.avancement) == [0.5, 0.5])
        #expect(f.avancement == 0.9)
    }

    /// m23 : la clé de dépliage d'une tâche la suit quand un plan apparaît ou disparaît avant elle ; deux tâches de même
    /// libellé dans un plan ont chacune leur clé.
    @Test func aTaskKeyDoesNotDependOnItsPosition() throws {
        func cles(_ plans: [PlanSnapshot]) throws -> [String: [String]] {
            let p = try premierePhase(frise(instantane(phases: [phase(1, .current, plans: plans)])))
            return Dictionary(uniqueKeysWithValues: p.plans.map { ($0.nom, $0.taches.map(\.cle)) })
        }
        let cible = plan("p2", titre: "Cible", taches: [tache("A"), tache("B")])
        let seul = try cles([cible])
        let apres = try cles([plan("p1", titre: "Nouveau", taches: [tache("A")]), cible])
        #expect(seul["p2"] == apres["p2"])
        // Le même libellé dans deux plans : deux clés.
        #expect(Set(apres.values.flatMap { $0 }).count == 3)
        #expect(Set(try #require(seul["p2"])).count == 2)
        let doublons = try cles([plan("p3", taches: [tache("Même"), tache("Même")])])
        #expect(Set(try #require(doublons["p3"])).count == 2)
        #expect(try cles([plan("p3", taches: [tache("Même"), tache("Même")])]) == doublons)
        // Une tâche qui disparaît avant elle ne change pas la clé de la suivante.
        let sans = try cles([plan("p2", titre: "Cible", taches: [tache("B")])])
        #expect(try #require(sans["p2"]).first == (try #require(seul["p2"]))[1])
    }

    @Test func onlyTheNextTaskShowsItsSteps() throws {
        let f = frise(instantane(phases: [phase(1, .current, plans: [plan(taches: [
            tache("Suivante", .inProgress, suivante: true, compte: "1/3", etapes: [etape("a", .done), etape("b", .next)]),
            tache("Autre", .todo, etapes: [etape("c")]),
            tache("Suivante sans étape", .todo, suivante: true),
        ])])]))
        let taches = try #require(try premierePhase(f).plans.first).taches
        #expect(taches.map(\.depliee) == [true, false, false])
        #expect(taches.map(\.estSuivante) == [true, false, true])
        #expect(taches.map(\.libelle) == ["Suivante", "Autre", "Suivante sans étape"])
        #expect(taches.map(\.etat) == [.inProgress, .todo, .todo])
        #expect(taches.first?.compte == "1/3")
        #expect(taches.first?.etapes == [EtapeAffichee(libelle: "a", etat: .done), EtapeAffichee(libelle: "b", etat: .next)])
        #expect(taches.map { $0.etapes.count } == [2, 1, 0])
    }

    // MARK: - Étapes avec vous et passages (phase 2 des bancs)

    /// Une case publiée par un Mac qui pose les champs des bancs : la marque, et pour un passage le rang de son étape.
    func caseBanc(_ libelle: String, _ etat: StepState = .todo, avecVous: Bool = false, de rang: Int? = nil) -> StepSnapshot {
        StepSnapshot(label: libelle, state: etat, withYou: avecVous ? true : nil, passageOf: rang)
    }

    func premiereTache(_ f: Frise) throws -> TacheAffichee {
        try #require(try premierePhase(f).plans.first?.taches.first)
    }

    /// Garde verte dès le départ, prouvée par M10 : l'instantané d'un Mac qui précède les champs garde ses étapes à plat,
    /// telles qu'avant, sans passage ni compte.
    @Test func anOldSnapshotShowsTheStepsAsBefore() throws {
        let f = frise(instantane(phases: [phase(1, .current, plans: [plan(taches: [
            tache("Suivante", .inProgress, suivante: true, compte: "1/3",
                  etapes: [etape("a", .done), etape("b", .next), etape("c")]),
        ])])]))
        let t = try premiereTache(f)
        #expect(t.etapes == [EtapeAffichee(libelle: "a", etat: .done), EtapeAffichee(libelle: "b", etat: .next),
                             EtapeAffichee(libelle: "c", etat: .todo)])
        #expect(t.resteAvecVous == 0)
        #expect(try premierePhase(f).resteAvecVous == 0)
    }

    @Test func aStepShowsItsPassagesAndItsCount() throws {
        let t = try premiereTache(frise(instantane(phases: [phase(1, .current, plans: [plan(taches: [
            tache("Banc", .inProgress, suivante: true, compte: "2/5 · 1 reportée", etapes: [
                caseBanc("Étape 1", .done, avecVous: true), caseBanc("P1", .done, de: 0), caseBanc("P2", .next, de: 0),
                caseBanc("P3", .deferred, de: 0), caseBanc("Étape 2", .todo, avecVous: true), caseBanc("P4", .todo, de: 4),
            ]),
        ])])])))
        #expect(t.etapes.map(\.libelle) == ["Étape 1", "Étape 2"])
        #expect(t.etapes.first?.passages.map(\.etat) == [.done, .next, .deferred])
        #expect(t.etapes.map(\.comptePassages) == ["1/2", "0/1"])
        #expect(t.etapes.map(\.comptePassagesDit) == ["1 passage fait sur 2", "0 passage fait sur 1"])
        #expect(t.etapes.map(\.passagesDeplies) == [true, false])
        #expect(t.etapes.map(\.avecVous) == [true, true])
        #expect(t.resteAvecVous == 1)
    }

    @Test func theNextStepAndItsFirstPassageBothCarryTheNextGlyph() throws {
        let t = try premiereTache(frise(instantane(phases: [phase(1, .current, plans: [plan(taches: [
            tache("Banc", .todo, suivante: true, compte: "0/3", etapes: [
                caseBanc("Étape", .next, avecVous: true), caseBanc("P1", .todo, de: 0), caseBanc("P2", .todo, de: 0),
            ]),
        ])])])))
        #expect(t.etapes.map(\.etat) == [.next])
        #expect(t.etapes.first?.passages.map(\.etat) == [.next, .todo])
    }

    @Test func allDeferredPassagesKeepTheChevronWithoutCount() throws {
        let t = try premiereTache(frise(instantane(phases: [phase(1, .current, plans: [plan(taches: [
            tache("Banc", .todo, suivante: true, compte: "0/1 · 2 reportées", etapes: [
                caseBanc("Étape", .next, avecVous: true), caseBanc("PA", .deferred, de: 0),
                caseBanc("PB", .deferred, de: 0),
            ]),
        ])])])))
        let e = try #require(t.etapes.first)
        #expect(e.passages.count == 2)
        #expect(e.comptePassages == nil)
        #expect(e.comptePassagesDit == nil)
    }

    /// La phase en cours compte ses tâches et ses cases hors tâche ; la phase cochée ne compte rien sur sa ligne, et ses
    /// tâches gardent leur compte.
    @Test func aPhaseAndItsTasksCarryWhatRemainsWithYou() throws {
        func planAvecVous() -> PlanSnapshot {
            PlanSnapshot(name: "plan-1", title: "Plan inventé", copyName: nil, checked: 0, total: 1, deferred: 0,
                         tasks: [tache("Banc", .todo, compte: "0/1", etapes: [caseBanc("Étape", .todo, avecVous: true)])],
                         waits: [], looseWithYou: 2)
        }
        let f = frise(instantane(phases: [phase(1, .done, plans: [planAvecVous()]),
                                          phase(2, .current, plans: [planAvecVous()])]))
        #expect(f.phases.map(\.resteAvecVous) == [0, 3])
        #expect(f.phases.map { $0.plans.flatMap(\.taches).map(\.resteAvecVous) } == [[1], [1]])
    }

    /// La clé du dépli des passages : la clé de la tâche et le rang de l'étape, que l'ajout d'un passage au-dessus ne
    /// change pas (comme sur le Mac, jamais un numéro de ligne).
    @Test func aPassageKeyIsTheTaskKeyAndTheStepRank() throws {
        func cles(_ etapes: [StepSnapshot]) throws -> (tache: String, passages: [String]) {
            let t = try premiereTache(frise(instantane(phases: [phase(1, .current, plans: [plan(taches: [
                tache("Banc", .todo, etapes: etapes),
            ])])])))
            return (t.cle, t.etapes.map(\.clePassages))
        }
        let avant = try cles([caseBanc("E1"), caseBanc("P1", de: 0), caseBanc("E2"), caseBanc("P2", de: 2)])
        #expect(avant.passages == ["\(avant.tache)#0", "\(avant.tache)#1"])
        let apres = try cles([caseBanc("E1"), caseBanc("P1", de: 0), caseBanc("P1 bis", de: 0), caseBanc("E2"),
                              caseBanc("P2", de: 3)])
        #expect(apres.passages == avant.passages)
    }

    /// La part d'une tâche, celle de son camembert : étapes faites sur étapes qui ne sont pas reportées, tirée des étapes
    /// de l'instantané, comme sur le Mac (demande de Djoko, 06/12/2026).
    @Test func theShareOfATaskComesFromItsSteps() throws {
        let f = frise(instantane(phases: [phase(1, .current, plans: [plan(taches: [
            tache("Une sur trois", .inProgress, suivante: true, compte: "1/3 · 1 reportée",
                  etapes: [etape("a", .done), etape("b", .next), etape("c", .todo), etape("d", .deferred)]),
            tache("Faite", .done, compte: "2/2", etapes: [etape("e", .done), etape("f", .done)]),
            tache("Toute reportée", .deferred, compte: "1 reportée", etapes: [etape("g", .deferred)]),
            tache("Sans étape", .todo),
        ])])]))
        let taches = try #require(try premierePhase(f).plans.first).taches
        #expect(taches.map(\.part) == [1.0 / 3.0, 1, 0, 0], "\(taches.map(\.part))")
    }

    /// La carte d'une question porte le titre de sa session, comme sur le Mac ; celle d'une relecture l'a déjà pour détail.
    @Test func aWaitCardCarriesItsSessionTitle() throws {
        let enTete = frise(instantane(attentes: [Temoin.attente("a"), Temoin.attente("b", kind: .review)]))
        #expect(enTete.attentes.map(\.session) == ["Session inventée", nil])
        let surUnPlan = frise(instantane(phases: [phase(1, .current, plans: [plan(attentes: [Temoin.attente("c")])])]))
        #expect(try premierePhase(surUnPlan).plans.first?.attentes.map(\.session) == ["Session inventée"])
    }

    @Test func theWaitingSessionsLabelIsTheMacOne() throws {
        let deux = frise(instantane(phases: [phase(1, .current, plans: [
            plan("p1", attentes: [Temoin.attente("a", kind: .question)]),
            plan("p2", attentes: [Temoin.attente("b", kind: .review)]),
        ])]))
        let p = try premierePhase(deux)
        #expect(p.sessionsQuiAttendent == "2 sessions vous attendent")
        #expect(p.sessionsQuiAttendent == Wording.waitingSessions(2))
        #expect(p.typesAttente == [.question, .review])

        let une = frise(instantane(phases: [phase(1, .current, plans: [plan(attentes: [Temoin.attente("a")])])]))
        #expect(try premierePhase(une).sessionsQuiAttendent == "1 session vous attend")
        let aucune = frise(instantane(phases: [phase(1, .current, plans: [plan()])]))
        #expect(try premierePhase(aucune).sessionsQuiAttendent == nil)
        #expect(try premierePhase(aucune).typesAttente.isEmpty)
    }

    @Test func unreadablePlansAreWarnings() throws {
        let f = frise(instantane(
            phases: [phase(1, .current, plans: [plan()], illisibles: ["plan-x.md", "plan-y.md"])],
            avertissements: ["Plan illisible : plan-x.md"]))
        #expect(try premierePhase(f).plansIllisibles == ["Plan illisible : plan-x.md", "Plan illisible : plan-y.md"])
        #expect(f.avertissements == ["Lecture incomplète : l'avancement peut être faux", "Plan illisible : plan-x.md"])
        #expect(frise(instantane(phases: [phase(1, .current)])).avertissements.isEmpty)
        #expect(try premierePhase(frise(instantane(phases: [phase(1, .current)]))).plansIllisibles.isEmpty)
    }

    // MARK: - Les attentes et le renvoi

    @Test func aWaitSaysItsAgeAndDetail() throws {
        let question = WaitSnapshot(id: "q", kind: .question, detail: "Quelle teinte ?", sessionTitle: "S1",
                                    since: FriseTests.maintenant.addingTimeInterval(-3 * 86_400))
        let relecture = WaitSnapshot(id: "r", kind: .review, detail: "Session à relire", sessionTitle: "S2",
                                     since: FriseTests.maintenant.addingTimeInterval(-20 * 60))
        let f = frise(instantane(attentes: [question, relecture]))
        #expect(f.attentes.map(\.enTete) == ["Vous attend depuis 3 j", "À relire depuis 20 min"])
        #expect(f.attentes.map(\.detail) == ["Quelle teinte ?", "Session à relire"])
        #expect(f.attentes.map(\.type) == [.question, .review])
        #expect(f.attentes.map(\.id) == ["q", "r"])
        // Le même âge sur une attente de plan.
        let surPlan = frise(instantane(phases: [phase(1, .current, plans: [plan(attentes: [question])])]))
        #expect(try #require(try premierePhase(surPlan).plans.first).attentes.map(\.enTete) == ["Vous attend depuis 3 j"])
    }

    @Test func thePointerOpensTheHomeRoadmap() throws {
        let renvoi = WaitPointerSnapshot(homeKey: "cle-maison", text: "2 attentes du dépôt sur la frise « Maison »", kind: .review, count: 2)
        let f = frise(instantane(renvoi: renvoi), mac: "MAC-Z")
        let r = try #require(f.renvoi)
        #expect(r.nomCible == RecordNaming.feuille(mac: "MAC-Z", key: "cle-maison"))
        #expect(r.texte == "2 attentes du dépôt sur la frise « Maison »")
        #expect(r.type == .review)
        #expect(frise(instantane()).renvoi == nil)
    }

    @Test func aFailedRoadmapKeepsItsWaitsAndPointer() throws {
        let renvoi = WaitPointerSnapshot(homeKey: "cle-maison", text: "1 attente du dépôt", kind: .question, count: 1)
        let f = frise(instantane(phases: [phase(1, .current)], avis: ["Fiche illisible"], attentes: [Temoin.attente("a")],
                                 renvoi: renvoi, echec: "Spec introuvable"))
        #expect(f.echec == "Spec introuvable")
        #expect(f.phases.isEmpty)
        #expect(f.attentes.map(\.id) == ["a"])
        #expect(f.renvoi?.nomCible == RecordNaming.feuille(mac: "MAC-1", key: "cle-maison"))
        #expect(f.avis == ["Fiche illisible"])
        #expect(frise(instantane()).echec == nil)
    }

    // MARK: - Le pied

    @Test func incompleteSessionsAreSaidInTheFooter() {
        let sans = frise(instantane(sessions: .incomplete))
        #expect(sans.avis == ["État des sessions illisible"])
        let avec = frise(instantane(sessions: .incomplete, avis: ["Fiche inventée illisible"]))
        #expect(avec.avis == ["Fiche inventée illisible"])
        let lue = frise(instantane(sessions: .read))
        #expect(lue.avis.isEmpty)
    }

    @Test func theFooterIsThePublicationOfItsOwnRoadmap() {
        let f = frise(instantane(), lien: .injoignable(depuis: FriseTests.maintenant))
        #expect(f.pied == Lecture.pied(publieLe: FriseTests.publieLe, lien: .injoignable(depuis: FriseTests.maintenant),
                                       maintenant: FriseTests.maintenant, fuseau: Temoin.fuseau))
        #expect(f.pied.texte.hasSuffix(" · iCloud injoignable"))
        #expect(f.pied.avertit)
        let vieille = frise(instantane(), publieLe: FriseTests.maintenant.addingTimeInterval(-7_200))
        #expect(vieille.pied.avertit)
    }

    // MARK: - Par le modèle

    func banc(_ feuilles: [FeuilleLue]) async -> Banc {
        let banc = Banc(SourceFactice([ModeleZoneTests.page(feuilles, jeton: "j")]), fichier: nil)
        _ = await banc.modele.rafraichir(.lancement)
        return banc
    }

    @Test func twoMacsWithTheSameKeyOpenTheirOwnFrise() async throws {
        let renvoi = WaitPointerSnapshot(homeKey: "cle-ailleurs", text: "1 attente du dépôt", kind: .question, count: 1)
        func feuille(_ mac: String, _ cle: String, titre: String, renvoi: WaitPointerSnapshot? = nil) -> FeuilleLue {
            Temoin.feuille(RecordNaming.feuille(mac: mac, key: cle), mac: mac,
                           instantane: Temoin.instantane(cle: cle, titre: titre, renvoi: renvoi))
        }
        let banc = await banc([
            feuille("MAC-A", "cle-1", titre: "Feuille du Mac A", renvoi: renvoi),
            feuille("MAC-B", "cle-1", titre: "Feuille du Mac B", renvoi: renvoi),
            feuille("MAC-A", "cle-ailleurs", titre: "Ailleurs du Mac A"),
            feuille("MAC-B", "cle-ailleurs", titre: "Ailleurs du Mac B"),
        ])
        let b = try #require(banc.modele.frise(nom: RecordNaming.feuille(mac: "MAC-B", key: "cle-1")))
        #expect(b.titre == "Feuille du Mac B")
        let cible = try #require(b.renvoi).nomCible
        #expect(cible == RecordNaming.feuille(mac: "MAC-B", key: "cle-ailleurs"))
        #expect(cible != RecordNaming.feuille(mac: "MAC-A", key: "cle-ailleurs"))
        #expect(banc.modele.frise(nom: cible)?.titre == "Ailleurs du Mac B")
        let a = try #require(banc.modele.frise(nom: RecordNaming.feuille(mac: "MAC-A", key: "cle-1")))
        #expect(a.titre == "Feuille du Mac A")
        #expect(banc.modele.frise(nom: try #require(a.renvoi).nomCible)?.titre == "Ailleurs du Mac A")
    }

    /// m21, arbitrage de la relecture finale (M8) : la ligne du renvoi reste en texte seul, sans lien, quand sa cible ne s'ouvre pas.
    @Test func aPointerToAnUnopenableRoadmapStaysAsPlainText() async throws {
        let renvoi = WaitPointerSnapshot(homeKey: "cle-ailleurs", text: "1 attente du dépôt", kind: .question, count: 1)
        let cible = RecordNaming.feuille(mac: "MAC-A", key: "cle-ailleurs")
        func feuille(_ cle: String, renvoi: WaitPointerSnapshot? = nil) -> FeuilleLue {
            Temoin.feuille(RecordNaming.feuille(mac: "MAC-A", key: cle), mac: "MAC-A",
                           instantane: Temoin.instantane(cle: cle, titre: "Feuille \(cle)", renvoi: renvoi))
        }
        let nomSource = RecordNaming.feuille(mac: "MAC-A", key: "cle-1")
        let ouvrable = await banc([feuille("cle-1", renvoi: renvoi), feuille("cle-ailleurs")])
        #expect(ouvrable.modele.frise(nom: nomSource)?.renvoi?.nomCible == cible)
        #expect(ouvrable.modele.frise(nom: nomSource)?.renvoi?.ouvrable == true)

        let absente = await banc([feuille("cle-1", renvoi: renvoi)])
        #expect(absente.modele.frise(nom: nomSource)?.renvoi?.ouvrable == false)
        #expect(absente.modele.frise(nom: nomSource)?.renvoi?.texte == "1 attente du dépôt")

        let illisible = await banc([feuille("cle-1", renvoi: renvoi), Temoin.feuille(cible, mac: "MAC-A", json: "pas du JSON")])
        #expect(illisible.modele.frise(nom: nomSource) != nil)
        #expect(illisible.modele.frise(nom: nomSource)?.renvoi?.ouvrable == false)

        let recente = await banc([feuille("cle-1", renvoi: renvoi),
                                  Temoin.feuille(cible, mac: "MAC-A", format: 99, json: #"{"format":99}"#)])
        #expect(recente.modele.frise(nom: nomSource)?.renvoi?.ouvrable == false)
    }

    @Test func aFriseOfTheModelUsesItsLinkAndClock() async throws {
        let banc = await banc([Temoin.feuille("F-1", publieLe: Temoin.date(12, 4, 16, 5))])
        // Le modèle est à 16:15 : la publication de 16:05 est fraîche.
        #expect(banc.modele.frise(nom: "F-1")?.pied.texte == "Mis à jour par le Mac à 16:05")
        banc.horloge.avancer(minutes: 120)
        #expect(banc.modele.frise(nom: "F-1")?.pied.avertit == true)
    }

    @Test func aRoadmapThatCannotBeOpenedHasNoFrise() async {
        let banc = await banc([
            Temoin.feuille("F-lisible"),
            Temoin.feuille("F-illisible", json: "pas du JSON"),
            Temoin.feuille("F-recente", format: 99, json: #"{"format":99}"#),
            Temoin.feuille("F-echec", instantane: Temoin.instantane(failure: "Spec introuvable")),
        ])
        #expect(banc.modele.frise(nom: "F-lisible") != nil)
        #expect(banc.modele.frise(nom: "F-illisible") == nil)
        #expect(banc.modele.frise(nom: "F-recente") == nil)
        #expect(banc.modele.frise(nom: "absente") == nil)
        #expect(banc.modele.frise(nom: "F-echec")?.echec == "Spec introuvable")
    }
}
