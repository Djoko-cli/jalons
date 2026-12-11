import CloudKit
import Foundation
import JalonsSnapshot
import Testing
@testable import JalonsLecture

/// Aucun test ne crée de conteneur iCloud : l'enregistrement de la demande se construit et se lit sans `CKContainer`.
@MainActor @Suite(.timeLimit(.minutes(1))) struct SuiviIPhoneTests {
    static let debut = Temoin.date(12, 4, 10, 0)
    static let plan6a = "2026-12-08-phase-6a-activite.md"

    // MARK: - Les pièces

    func plan(_ nom: String, _ titre: String, cochees: Int = 1, total: Int = 4) -> PlanSnapshot {
        PlanSnapshot(name: nom, title: titre, copyName: nil, checked: cochees, total: total, deferred: 0, tasks: [], waits: [])
    }

    func phase(_ numero: Int, _ plans: [PlanSnapshot]) -> PhaseSnapshot {
        PhaseSnapshot(number: numero, title: "Phase \(numero) inventée", state: .current, progress: 0.5, subtitle: "",
                      subtitleIsWarning: false, plans: plans, unreadablePlans: [])
    }

    func frise(_ phases: [PhaseSnapshot], echec: String? = nil) -> Frise {
        let maintenant = Temoin.date(12, 4, 17, 5)
        return Lecture.frise(Temoin.instantane(failure: echec, phases: phases), mac: "MAC-1", publieLe: Temoin.date(12, 4, 16, 5),
                             lien: .lu(maintenant), maintenant: maintenant, fuseau: Temoin.fuseau)
    }

    func etat(_ etape: EtatSuivi.Etape) -> EtatSuivi {
        EtatSuivi(etape: etape, phase: 6, plan: "a", tache: 1, taches: 9, titreTache: "Tâche inventée", cochees: 0, cases: 11,
                  calculeLe: 0)
    }

    func vue(_ id: String, apres secondes: TimeInterval = 0, jeton: Bool = true, etat: EtatSuivi? = nil) -> ActiviteVue {
        ActiviteVue(id: id, feuille: "feuille-inventee", plan: Self.plan6a, aUnJeton: jeton,
                    debut: Self.debut.addingTimeInterval(secondes), etatPublie: etat)
    }

    func actions(_ activites: [ActiviteVue], reglage: Bool = true, depot: String? = nil, apres: TimeInterval = 60) -> [ActionSuivi] {
        ReconciliationSuivi.actions(reglage: reglage, activites: activites, depot: depot,
                                    maintenant: Self.debut.addingTimeInterval(apres))
    }

    // MARK: - Le réglage et les plans suivables

    @Test func theSettingIsOffByDefault() {
        #expect(!ReconciliationSuivi.reglageActif(nil))
        #expect(ReconciliationSuivi.reglageActif(true))
        #expect(!ReconciliationSuivi.reglageActif(false))
        #expect(!ReconciliationSuivi.reglageActif("oui"))
    }

    @Test func aCheckedPlanIsNotFollowable() {
        let f = frise([phase(6, [plan(Self.plan6a, "Fini", cochees: 4, total: 4), plan("2026-12-09-phase-6b-volume.md", "Reste")])])
        #expect(f.plansSuivables.map(\.nom) == ["2026-12-09-phase-6b-volume.md"])
    }

    @Test func followablePlansKeepThePhaseOrderAndTheirLabels() {
        let f = frise([phase(5, [plan("2026-12-01-phase-5-socle.md", "Socle")]),
                       phase(6, [plan(Self.plan6a, "Activité en direct"), plan("2026-12-09-phase-6b-volume.md", "Volume")]),
                       phase(7, [plan("notes-libres.md", "Fin")])])
        #expect(f.plansSuivables.map(\.libelle) == ["Phase 5 — Socle", "Plan 6a — Activité en direct", "Plan 6b — Volume", "Phase 7 — Fin"])
        #expect(f.plansSuivables.map(\.phase) == [5, 6, 6, 7])
        #expect(f.plansSuivables.map(\.id) == f.plansSuivables.map(\.nom))
    }

    @Test func aFailedSheetHasNoFollowablePlan() {
        let phases = [phase(6, [plan(Self.plan6a, "Activité en direct")])]
        #expect(frise(phases).plansSuivables.count == 1)
        #expect(frise(phases, echec: "spec introuvable").plansSuivables.isEmpty)
    }

    @Test func theInitialStateIsTheMacsStateAtItsPublicationTime() async {
        let publieLe = Temoin.date(12, 4, 16, 5)
        let instantane = Temoin.instantane(cle: "cle-1", phases: [phase(6, [plan(Self.plan6a, "Activité en direct")])])
        let feuille = Temoin.feuille("F-1", mac: "MAC-1", publieLe: publieLe, instantane: instantane)
        let banc = Banc(SourceFactice([ModeleZoneTests.page([feuille], jeton: "j1")]), fichier: nil)
        _ = await banc.modele.rafraichir(.lancement)
        let etat = banc.modele.etatSuivi(nom: "F-1", plan: Self.plan6a)
        #expect(etat?.etape == .enCours)
        #expect(etat?.phase == 6)
        #expect(etat?.plan == "a")
        #expect(etat?.calculeLe == publieLe.timeIntervalSince1970)
        #expect(banc.modele.etatSuivi(nom: "F-absente", plan: Self.plan6a) == nil)
        #expect(banc.modele.macDeFeuille(nom: "F-1") == "MAC-1")
        #expect(banc.modele.macDeFeuille(nom: "F-absente") == nil)
    }

    // MARK: - Un nouveau suivi et son échec

    /// Décision de Djoko, 10/12/2026 : le nouveau suivi retire aussi la tuile finie d'un suivi précédent.
    @Test func aNewFollowRemovesEveryOtherTileLiveOrFinished() {
        let affichees = [ActiviteAffichee(id: "vivante", vivante: true), ActiviteAffichee(id: "finie", vivante: false),
                         ActiviteAffichee(id: "nouvelle", vivante: true)]
        #expect(ReconciliationSuivi.retraitsAuNouveauSuivi(affichees: affichees, nouvelle: "nouvelle") == ["vivante", "finie"])
        #expect(ReconciliationSuivi.retraitsAuNouveauSuivi(affichees: [affichees[2]], nouvelle: "nouvelle").isEmpty)
        #expect(ReconciliationSuivi.retraitsAuNouveauSuivi(affichees: [], nouvelle: "nouvelle").isEmpty)
    }

    @Test func aFailedFollowSaysWhyInAFewWords() {
        #expect(EchecSuivi.titre == "Le suivi n'a pas pu démarrer")
        #expect(EchecSuivi.etatIntrouvable.raison == "Le plan est introuvable dans l'état publié par le Mac.")
        #expect(EchecSuivi.activiteRefusee.raison
                == "L'Activité en direct a été refusée. Autorisez-la dans les Réglages de l'iPhone.")
    }

    /// G2 : seul un refus de l'utilisateur envoie aux Réglages ; une limite atteinte ou une demande mal formée le dit
    /// autrement, sans lui demander d'autoriser quoi que ce soit.
    @Test func onlyAUserRefusalSendsToTheSettings() {
        #expect(EchecSuivi.apresEchecDeDemande(refuseParLUtilisateur: true) == .activiteRefusee)
        #expect(EchecSuivi.apresEchecDeDemande(refuseParLUtilisateur: false) == .activiteImpossible)
        #expect(EchecSuivi.activiteRefusee.raison.contains("Réglages"))
        #expect(!EchecSuivi.activiteImpossible.raison.contains("Réglages"))
        #expect(!EchecSuivi.activiteImpossible.raison.contains("Autorise"))
        #expect(EchecSuivi.activiteImpossible.raison != EchecSuivi.etatIntrouvable.raison)
        // M9 : « refusée » est le mot du refus de l'utilisateur ; la limite et la demande invalide se disent autrement.
        #expect(EchecSuivi.activiteImpossible.raison
                == "iOS n'a pas pu lancer l'Activité en direct (trop d'Activités en cours ou demande invalide). Réessayez dans un moment.")
    }

    // MARK: - La réconciliation

    @Test func turningTheSettingOffEndsEveryActivityAndWithdrawsTheDemande() {
        let deux = [vue("a"), vue("b", apres: 30)]
        #expect(actions(deux, reglage: false, depot: "b") == [.terminer(id: "a", immediate: true), .terminer(id: "b", immediate: true), .retirer])
        #expect(actions(deux, reglage: false, depot: nil) == [.terminer(id: "a", immediate: true), .terminer(id: "b", immediate: true)])
        #expect(actions([], reglage: false, depot: "b") == [.retirer])
    }

    @Test func aSecondActivityEndsTheOlderOne() {
        #expect(actions([vue("nouvelle", apres: 30), vue("ancienne")], depot: "ancienne")
                == [.terminer(id: "ancienne", immediate: true), .deposer(id: "nouvelle")])
        #expect(actions([vue("ancienne"), vue("nouvelle", apres: 30)])
                == [.terminer(id: "ancienne", immediate: true), .deposer(id: "nouvelle")])
    }

    @Test func anEndedStateEndsTheActivityLocally() {
        let fin = [ActionSuivi.terminer(id: "a", immediate: false), .retirer]
        for etape in [EtatSuivi.Etape.fini, .introuvable, .arrete] {
            #expect(actions([vue("a", etat: etat(etape))], depot: "a") == fin)
        }
        #expect(actions([vue("a", etat: etat(.enCours))]) == [.deposer(id: "a")])
        #expect(actions([vue("a", etat: etat(.attend))]) == [.deposer(id: "a")])
        #expect(actions([vue("a")], apres: 28_199) == [.deposer(id: "a")])
        #expect(actions([vue("a")], apres: 28_200) == fin)
    }

    @Test func aRunningActivityRedepositsItsDemande() {
        #expect(actions([vue("a")], depot: "a") == [.deposer(id: "a")])
        #expect(actions([vue("a")], depot: nil) == [.deposer(id: "a")])
        #expect(actions([vue("a")], depot: "autre") == [.deposer(id: "a")])
    }

    @Test func noActivityButADepositWithdrawsIt() {
        #expect(actions([], depot: "a") == [.retirer])
        #expect(actions([], depot: nil).isEmpty)
    }

    @Test func anActivityWithoutTokenWaits() {
        #expect(actions([vue("a", jeton: false)], depot: nil).isEmpty)
        #expect(actions([vue("a", jeton: false)], depot: "a").isEmpty)
        #expect(actions([vue("a", jeton: true)], depot: nil) == [.deposer(id: "a")])
    }

    @Test func endingTheOldActivityNeverWithdrawsTheNewDemande() {
        #expect(ReconciliationSuivi.surFin("ancienne", enCours: [vue("ancienne"), vue("nouvelle", apres: 30)]) == nil)
        #expect(ReconciliationSuivi.surFin("ancienne", enCours: [vue("nouvelle", apres: 30)]) == nil)
        #expect(ReconciliationSuivi.surFin("nouvelle", enCours: [vue("nouvelle", apres: 30)]) == .retirer)
        #expect(ReconciliationSuivi.surFin("nouvelle", enCours: []) == .retirer)
    }

    // MARK: - La mémoire du dépôt et l'état de fin

    @Test func aFailedWithdrawalKeepsTheDeposit() {
        #expect(ReconciliationSuivi.depotApres(.retirer, reussie: false, depot: "a") == "a")
        #expect(ReconciliationSuivi.depotApres(.retirer, reussie: true, depot: "a") == nil)
        #expect(ReconciliationSuivi.depotApres(.terminer(id: "a", immediate: true), reussie: true, depot: "a") == "a")
    }

    @Test func aDepositIsRememberedOnlyWhenItSucceeds() {
        #expect(ReconciliationSuivi.depotApres(.deposer(id: "b"), reussie: false, depot: "a") == "a")
        #expect(ReconciliationSuivi.depotApres(.deposer(id: "b"), reussie: false, depot: nil) == nil)
        #expect(ReconciliationSuivi.depotApres(.deposer(id: "b"), reussie: true, depot: "a") == "b")
    }

    func etat(_ etape: EtatSuivi.Etape, le calculeLe: Double, titre: String = "Tâche inventée") -> EtatSuivi {
        EtatSuivi(etape: etape, phase: 6, plan: "a", tache: 1, taches: 9, titreTache: titre, cochees: 0, cases: 11, calculeLe: calculeLe)
    }

    static let fin: TimeInterval = 28_200

    @Test func aLocalEndAtTheMaximumDurationKeepsTheMacsTime() {
        let contenu = etat(.enCours, le: 1_000)
        let publie = etat(.enCours, le: 500, titre: "Plus ancienne")
        var attendu = contenu
        attendu.etape = .arrete
        let apres = Self.debut.addingTimeInterval(Self.fin)
        // l'état lu manque : l'état du contenu, jamais un état daté de l'iPhone
        #expect(ReconciliationSuivi.etatDeFin(publie: nil, contenu: contenu, debut: Self.debut, maintenant: apres) == attendu)
        #expect(ReconciliationSuivi.etatDeFin(publie: nil, contenu: contenu, debut: Self.debut, maintenant: apres)?.calculeLe == 1_000)
        // l'état lu est plus vieux que le contenu : le contenu
        #expect(ReconciliationSuivi.etatDeFin(publie: publie, contenu: contenu, debut: Self.debut, maintenant: apres) == attendu)
        // l'état lu est plus récent : lui
        let recent = etat(.enCours, le: 2_000, titre: "Plus récente")
        var attenduRecent = recent
        attenduRecent.etape = .arrete
        #expect(ReconciliationSuivi.etatDeFin(publie: recent, contenu: contenu, debut: Self.debut, maintenant: apres) == attenduRecent)
        #expect(ReconciliationSuivi.etatDeFin(publie: recent, contenu: contenu, debut: Self.debut, maintenant: apres)?.calculeLe == 2_000)
    }

    @Test func oneSecondBeforeTheMaximumDurationThereIsNoLocalEnd() {
        let contenu = etat(.enCours, le: 1_000)
        let avant = Self.debut.addingTimeInterval(Self.fin - 1)
        #expect(ReconciliationSuivi.etatDeFin(publie: nil, contenu: contenu, debut: Self.debut, maintenant: avant) == nil)
        #expect(ReconciliationSuivi.etatDeFin(publie: etat(.enCours, le: 2_000), contenu: contenu, debut: Self.debut,
                                              maintenant: avant) == nil)
    }

    @Test func anEndPushedByTheMacMoreRecentThanTheReadStateIsKeptAsItIs() {
        let publie = etat(.enCours, le: 500)
        for etape in [EtatSuivi.Etape.fini, .introuvable, .arrete] {
            let fin = etat(etape, le: 1_000, titre: "Fin poussée")
            #expect(ReconciliationSuivi.etatDeFin(publie: publie, contenu: fin, debut: Self.debut,
                                                  maintenant: Self.debut.addingTimeInterval(60)) == fin)
            #expect(ReconciliationSuivi.etatDeFin(publie: nil, contenu: fin, debut: Self.debut,
                                                  maintenant: Self.debut.addingTimeInterval(30_000)) == fin)
        }
    }

    @Test func aPublishedEndIsKeptAsItIs() {
        let contenu = etat(.enCours, le: 500)
        for etape in [EtatSuivi.Etape.fini, .introuvable, .arrete] {
            let publie = etat(etape, le: 1_000)
            #expect(ReconciliationSuivi.etatDeFin(publie: publie, contenu: contenu, debut: Self.debut,
                                                  maintenant: Self.debut.addingTimeInterval(60)) == publie)
            #expect(ReconciliationSuivi.etatDeFin(publie: publie, contenu: contenu, debut: Self.debut,
                                                  maintenant: Self.debut.addingTimeInterval(30_000)) == publie)
        }
    }

    @Test func theMostRecentOfTheReadStateAndTheContentStartsAnyEnd() {
        let contenu = etat(.enCours, le: 1_000)
        #expect(ReconciliationSuivi.leplusRecent(publie: nil, contenu: contenu) == contenu)
        #expect(ReconciliationSuivi.leplusRecent(publie: etat(.fini, le: 500), contenu: contenu) == contenu)
        let recent = etat(.fini, le: 2_000)
        #expect(ReconciliationSuivi.leplusRecent(publie: recent, contenu: contenu) == recent)
    }

    // MARK: - Le lien et l'enregistrement

    @Test func theActivityLinkCarriesItsSource() throws {
        let avec = try #require(URL(string: "jalons://feuille/feuille-inventee?source=activite"))
        let sans = try #require(URL(string: "jalons://feuille/feuille-inventee"))
        #expect(Liens.source(avec) == "activite")
        #expect(Liens.feuille(avec) == "feuille-inventee")
        #expect(Liens.source(sans) == nil)
        #expect(Liens.feuille(sans) == "feuille-inventee")
    }

    @Test func theDemandeRecordCarriesTheSchemaFieldsOnly() {
        let demande = DemandeSuivi(jeton: "c0ffee0123456789feed", feuille: "feuille-inventee", mac: "MAC-1", plan: Self.plan6a,
                                   debut: Self.debut, environnement: .development, activite: "ACTIVITE-1")
        let enregistrement = CloudKitSourceZone.enregistrementSuivi(demande)
        #expect(enregistrement.recordType == CloudSchema.Suivi.type)
        #expect(enregistrement.recordID.recordName == CloudSchema.Suivi.nom)
        #expect(enregistrement.recordID.zoneID.zoneName == CloudSchema.zone)
        let champs = [CloudSchema.Suivi.jeton, CloudSchema.Suivi.feuille, CloudSchema.Suivi.mac, CloudSchema.Suivi.plan,
                      CloudSchema.Suivi.debut, CloudSchema.Suivi.environnement, CloudSchema.Suivi.activite]
        #expect(enregistrement.allKeys().sorted() == champs.sorted())
        #expect(enregistrement.allKeys().count == 7)
        #expect(enregistrement[CloudSchema.Suivi.jeton] as? String == "c0ffee0123456789feed")
        #expect(enregistrement[CloudSchema.Suivi.feuille] as? String == "feuille-inventee")
        #expect(enregistrement[CloudSchema.Suivi.mac] as? String == "MAC-1")
        #expect(enregistrement[CloudSchema.Suivi.plan] as? String == Self.plan6a)
        #expect(enregistrement[CloudSchema.Suivi.debut] as? Date == Self.debut)
        #expect(enregistrement[CloudSchema.Suivi.environnement] as? String == "development")
        #expect(enregistrement[CloudSchema.Suivi.activite] as? String == "ACTIVITE-1")
    }
}
