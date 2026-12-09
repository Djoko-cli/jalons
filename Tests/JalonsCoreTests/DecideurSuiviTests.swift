import Foundation
import JalonsSnapshot
import Testing
@testable import JalonsCore

/// La décision du Mac sur le suivi d'un plan : quand envoyer, avec quelle priorité, quand s'arrêter. Valeurs inventées.
@Suite struct DecideurSuiviTests {
    private let maintenant = Date(timeIntervalSince1970: 1_796_750_116)
    private let jeton = "aabbccddeeff00112233"

    private func demande(debutIl: TimeInterval = 100, jeton: String? = nil) -> DemandeSuivi {
        DemandeSuivi(jeton: jeton ?? self.jeton, feuille: "feuille-demo", mac: "mac-demo", plan: "phase-6a-essai.md",
                     debut: maintenant.addingTimeInterval(-debutIl), environnement: .development, activite: "activite-1")
    }

    private func etat(_ etape: EtatSuivi.Etape = .enCours, phase: Int = 6, plan: String? = "a", tache: Int = 3,
                      taches: Int = 9, titre: String = "Titre", cochees: Int = 12, cases: Int = 40,
                      calculeLe: Double = 0) -> EtatSuivi {
        EtatSuivi(etape: etape, phase: phase, plan: plan, tache: tache, taches: taches, titreTache: titre,
                  cochees: cochees, cases: cases, calculeLe: calculeLe)
    }

    private func memoire(_ etat: EtatSuivi, envoyeIl: TimeInterval = 10, reprendreDans: TimeInterval? = nil,
                         finie: Bool = false, arretee: Bool = false, jeton: String? = nil) -> MemoireSuivi {
        MemoireSuivi(jeton: jeton ?? self.jeton, dernierEtat: etat, envoyeLe: maintenant.addingTimeInterval(-envoyeIl),
                     reprendreLe: reprendreDans.map { maintenant.addingTimeInterval($0) }, finie: finie, arretee: arretee)
    }

    private func decide(_ demande: DemandeSuivi, _ etat: EtatSuivi, attente: TimeInterval? = nil,
                        _ memoire: MemoireSuivi? = nil, a instant: Date? = nil) -> EnvoiSuivi? {
        let heure = instant ?? maintenant
        return DecideurSuivi.decider(demande, etat: etat, attenteDepuis: attente.map { heure.addingTimeInterval(-$0) },
                                     memoire: memoire, maintenant: heure)
    }

    // MARK: - envoi d'un état

    @Test func aNewDemandeSendsTheStateAtOnceInHighPriority() throws {
        let courant = etat(calculeLe: maintenant.timeIntervalSince1970)
        let envoi = try #require(decide(demande(), courant))
        #expect(envoi.evenement == .update)
        #expect(envoi.priorite == 10)
        #expect(envoi.raison == "changement")
        #expect(envoi.etat == courant)
        #expect(envoi.retraitLe == nil)
    }

    @Test func anUnchangedStateWaitsForTheHeartbeat() throws {
        let courant = etat(calculeLe: maintenant.timeIntervalSince1970)
        #expect(decide(demande(), courant, memoire(etat(), envoyeIl: 1_199)) == nil)
        let envoi = try #require(decide(demande(), courant, memoire(etat(), envoyeIl: 1_200)))
        #expect(envoi.evenement == .update)
        #expect(envoi.priorite == 5)
        #expect(envoi.raison == "battement")
    }

    @Test func aTaskChangeIsSentInHighPriority() throws {
        let variantes: [(String, EtatSuivi)] = [
            ("tache", etat(tache: 4)), ("phase", etat(phase: 7)), ("plan", etat(plan: "b")),
            ("plan absent", etat(plan: nil)), ("taches", etat(taches: 10)), ("titreTache", etat(titre: "Autre")),
            ("etape", etat(.arrete)),
        ]
        for (nom, courant) in variantes {
            let envoi = try #require(decide(demande(), courant, memoire(etat())), "\(nom)")
            #expect(envoi.priorite == 10, "\(nom)")
            #expect(envoi.raison == "changement", "\(nom)")
        }
        // un changement de tâche avec des cases qui changent aussi reste en priorité 10
        let mixte = try #require(decide(demande(), etat(tache: 4, cochees: 13), memoire(etat())))
        #expect(mixte.priorite == 10)
    }

    @Test func aBoxCountChangeIsSentInLowPriority() throws {
        for courant in [etat(cochees: 13), etat(cases: 41), etat(cochees: 11)] {
            let envoi = try #require(decide(demande(), courant, memoire(etat())))
            #expect(envoi.evenement == .update)
            #expect(envoi.priorite == 5)
            #expect(envoi.raison == "cases")
        }
    }

    @Test func theComputationTimeAloneIsNotAChange() {
        let courant = etat(calculeLe: maintenant.timeIntervalSince1970)
        #expect(decide(demande(), courant, memoire(etat(calculeLe: 0))) == nil)
        #expect(decide(demande(), courant, memoire(etat(calculeLe: 5))) == nil)
    }

    // MARK: - l'attente (D9)

    @Test func aWaitIsShownAtOnceInHighPriority() throws {
        let envoi = try #require(decide(demande(), etat(.attend), attente: 5, memoire(etat(.enCours))))
        #expect(envoi.evenement == .update)
        #expect(envoi.priorite == 10)
        #expect(envoi.raison == "changement")
        #expect(envoi.etat.etape == .attend)
    }

    @Test func aWaitEndsTheFollowAtTwoMinutes() throws {
        let suivi = memoire(etat(.attend))
        #expect(decide(demande(debutIl: 500), etat(.attend), attente: 119, suivi) == nil)
        let fin = try #require(decide(demande(debutIl: 500), etat(.attend), attente: 120, suivi))
        #expect(fin.evenement == .end)
        #expect(fin.raison == "attente")
        #expect(fin.priorite == 10)
        #expect(fin.etat.etape == .attend)
        // la fin d'attente l'emporte sur l'annonce d'un changement
        let neuf = try #require(decide(demande(debutIl: 500), etat(.attend), attente: 130, memoire(etat(.enCours))))
        #expect(neuf.evenement == .end)
        #expect(neuf.raison == "attente")
        // sans attente connue, un état `attend` ne finit pas
        #expect(decide(demande(debutIl: 500), etat(.attend), attente: nil, suivi) == nil)
    }

    /// D9 (décision de Djoko, 10/12/2026) : les 2 min comptent depuis le plus tardif de la naissance de l'attente et du
    /// début du suivi.
    @Test func aWaitOlderThanTheFollowCountsFromTheFollowStart() throws {
        let d = demande(debutIl: 100)
        let nee = d.debut.addingTimeInterval(-300)
        let suivi = memoire(etat(.attend))
        func a(_ secondes: TimeInterval) -> EnvoiSuivi? {
            DecideurSuivi.decider(d, etat: etat(.attend), attenteDepuis: nee, memoire: suivi,
                                  maintenant: d.debut.addingTimeInterval(secondes))
        }
        #expect(a(119) == nil)
        let fin = try #require(a(120))
        #expect(fin.evenement == .end)
        #expect(fin.raison == "attente")
    }

    @Test func aWaitBornAfterTheFollowStartKeepsItsTwoMinutes() throws {
        let d = demande(debutIl: 100)
        let nee = d.debut.addingTimeInterval(30)
        let suivi = memoire(etat(.attend))
        func a(_ secondes: TimeInterval) -> EnvoiSuivi? {
            DecideurSuivi.decider(d, etat: etat(.attend), attenteDepuis: nee, memoire: suivi,
                                  maintenant: d.debut.addingTimeInterval(secondes))
        }
        #expect(a(30 + 119) == nil)
        let fin = try #require(a(30 + 120))
        #expect(fin.evenement == .end)
        #expect(fin.raison == "attente")
        // une seconde avant la fin comptée depuis le début : l'attente née plus tard ne finit pas
        #expect(a(119) == nil)
    }

    @Test func theNextInstantOfAnOlderWaitIsTwoMinutesAfterTheFollowStart() {
        let d = demande(debutIl: 100)
        let prochain = DecideurSuivi.prochainInstant(d, etat: etat(.attend), attenteDepuis: d.debut.addingTimeInterval(-300),
                                                     memoire: memoire(etat(.attend), envoyeIl: 10), maintenant: maintenant)
        #expect(prochain == d.debut.addingTimeInterval(120))
    }

    @Test func aWaitResolvedBeforeTwoMinutesResumesTheFollow() throws {
        let suivi = memoire(etat(.attend), envoyeIl: 60)
        let reprise = try #require(decide(demande(), etat(.enCours), attente: nil, suivi))
        #expect(reprise.evenement == .update)
        #expect(reprise.priorite == 10)
        #expect(reprise.raison == "changement")
        // une attente restée dans le calcul n'arrête pas un état qui n'attend plus
        let ancienne = try #require(decide(demande(), etat(.enCours), attente: 130, suivi))
        #expect(ancienne.evenement == .update)
    }

    // MARK: - les fins

    @Test func aFinishedPlanEndsWithAFifteenMinuteDismissal() throws {
        let envoi = try #require(decide(demande(), etat(.fini, tache: 9), memoire(etat())))
        #expect(envoi.evenement == .end)
        #expect(envoi.raison == "fini")
        #expect(envoi.priorite == 10)
        #expect(envoi.etat.etape == .fini)
        #expect(envoi.retraitLe == maintenant.addingTimeInterval(900))
    }

    @Test func anUnfoundPlanEnds() throws {
        let envoi = try #require(decide(demande(), etat(.introuvable, phase: 0, plan: nil, tache: 0, taches: 0, titre: "",
                                                        cochees: 0, cases: 0), memoire(etat())))
        #expect(envoi.evenement == .end)
        #expect(envoi.raison == "introuvable")
        #expect(envoi.priorite == 10)
        #expect(envoi.retraitLe == maintenant.addingTimeInterval(900))
    }

    @Test func theMacEndsTheActivityAtSevenHoursFifty() throws {
        let avant = try #require(decide(demande(debutIl: 28_199), etat(), nil))
        #expect(avant.evenement == .update)
        let fin = try #require(decide(demande(debutIl: 28_200), etat(), nil))
        #expect(fin.evenement == .end)
        #expect(fin.raison == "duree")
        #expect(fin.priorite == 10)
        #expect(fin.etat.etape == .arrete)
        #expect(fin.retraitLe == maintenant.addingTimeInterval(900))
        // la durée l'emporte sur un plan fini
        let finie = try #require(decide(demande(debutIl: 28_200), etat(.fini), memoire(etat())))
        #expect(finie.raison == "duree")
        #expect(finie.etat.etape == .arrete)
    }

    @Test func nothingIsSentPastEightHours() throws {
        let derniere = try #require(decide(demande(debutIl: 28_799), etat(), nil))
        #expect(derniere.evenement == .end)
        #expect(derniere.raison == "duree")
        #expect(decide(demande(debutIl: 28_800), etat(), nil) == nil)
        #expect(decide(demande(debutIl: 30_000), etat(.fini), memoire(etat())) == nil)
    }

    @Test func nothingFollowsAnEnd() {
        let changement = etat(tache: 5)
        #expect(decide(demande(), changement, memoire(etat(), finie: true)) == nil)
        #expect(decide(demande(), etat(.fini), memoire(etat(), finie: true)) == nil)
        #expect(decide(demande(), changement, memoire(etat(), arretee: true)) == nil)
        #expect(decide(demande(debutIl: 28_300), etat(), memoire(etat(), finie: true)) == nil)
        #expect(DecideurSuivi.prochainInstant(demande(), etat: etat(), attenteDepuis: nil,
                                              memoire: memoire(etat(), finie: true), maintenant: maintenant) == nil)
        #expect(DecideurSuivi.prochainInstant(demande(), etat: etat(), attenteDepuis: nil,
                                              memoire: memoire(etat(), arretee: true), maintenant: maintenant) == nil)
    }

    @Test func aPendingRetryHoldsEverythingEvenAnEnd() {
        #expect(decide(demande(), etat(tache: 5), memoire(etat(), reprendreDans: 1)) == nil)
        #expect(decide(demande(), etat(.fini), memoire(etat(), reprendreDans: 1)) == nil)
        #expect(decide(demande(debutIl: 28_300), etat(), memoire(etat(), reprendreDans: 1)) == nil)
    }

    // MARK: - mémoire d'un autre jeton, futur

    @Test func aNewTokenStartsAfresh() throws {
        let ancienne = memoire(etat(), reprendreDans: 600, finie: true, arretee: true, jeton: "0011223344556677")
        let envoi = try #require(decide(demande(), etat(), ancienne))
        #expect(envoi.evenement == .update)
        #expect(envoi.priorite == 10)
        #expect(envoi.raison == "changement")
        #expect(DecideurSuivi.prochainInstant(demande(), etat: etat(), attenteDepuis: nil, memoire: ancienne,
                                              maintenant: maintenant) == maintenant.addingTimeInterval(28_100))
    }

    @Test func aDemandeFromTheFutureCountsFromNow() throws {
        let futur = demande(debutIl: -5_000)
        let envoi = try #require(decide(futur, etat(), nil))
        #expect(envoi.evenement == .update)
        let fin = try #require(decide(futur, etat(.fini), memoire(etat())))
        #expect(fin.expireLe == maintenant.addingTimeInterval(28_800))
        #expect(DecideurSuivi.prochainInstant(futur, etat: etat(), attenteDepuis: nil, memoire: nil,
                                              maintenant: maintenant) == maintenant.addingTimeInterval(28_200))
    }

    // MARK: - dates des envois

    @Test func theStaleDateIsOneHourAfterTheSending() throws {
        let envoi = try #require(decide(demande(), etat(), nil))
        #expect(envoi.perimeLe == maintenant.addingTimeInterval(3_600))
        #expect(envoi.expireLe == envoi.perimeLe)
        let fin = try #require(decide(demande(), etat(.fini), memoire(etat())))
        #expect(fin.perimeLe == maintenant.addingTimeInterval(3_600))
        let battement = try #require(decide(demande(), etat(), memoire(etat(), envoyeIl: 1_300)))
        #expect(battement.perimeLe == maintenant.addingTimeInterval(3_600))
        #expect(battement.expireLe == battement.perimeLe)
    }

    @Test func anEndIsKeptByAPNsUntilEightHours() throws {
        let fini = try #require(decide(demande(debutIl: 1_000), etat(.fini), memoire(etat())))
        #expect(fini.expireLe == maintenant.addingTimeInterval(-1_000 + 28_800))
        #expect(fini.expireLe != fini.perimeLe)
        let duree = try #require(decide(demande(debutIl: 28_300), etat(), nil))
        #expect(duree.expireLe == maintenant.addingTimeInterval(-28_300 + 28_800))
        let attente = try #require(decide(demande(debutIl: 500), etat(.attend), attente: 200, memoire(etat(.attend))))
        #expect(attente.expireLe == maintenant.addingTimeInterval(-500 + 28_800))
    }

    // MARK: - prochain instant

    @Test func theNextInstantIsTheNearestDecision() {
        func prochain(_ debutIl: TimeInterval, _ courant: EtatSuivi, attente: TimeInterval? = nil,
                      _ suivi: MemoireSuivi?) -> Date? {
            DecideurSuivi.prochainInstant(demande(debutIl: debutIl), etat: courant,
                                          attenteDepuis: attente.map { maintenant.addingTimeInterval(-$0) },
                                          memoire: suivi, maintenant: maintenant)
        }
        // attente : 120 - 30 = 90 s
        #expect(prochain(100, etat(.attend), attente: 30, memoire(etat(.attend), envoyeIl: 10))
                == maintenant.addingTimeInterval(90))
        // l'attente ne compte que pour un état `attend`
        #expect(prochain(100, etat(.enCours), attente: 30, memoire(etat(), envoyeIl: 10))
                == maintenant.addingTimeInterval(1_190))
        // battement : 1 200 - 10
        #expect(prochain(100, etat(), memoire(etat(), envoyeIl: 10)) == maintenant.addingTimeInterval(1_190))
        // 7 h 50 : 28 200 - 28 000 = 200 s, avant le battement
        #expect(prochain(28_000, etat(), memoire(etat(), envoyeIl: 10)) == maintenant.addingTimeInterval(200))
        // sans mémoire, seulement 7 h 50
        #expect(prochain(100, etat(), nil) == maintenant.addingTimeInterval(28_100))
        // une échéance passée ne compte plus : l'attente de 200 s est derrière, le battement reste
        #expect(prochain(500, etat(.attend), attente: 200, memoire(etat(.attend), envoyeIl: 10))
                == maintenant.addingTimeInterval(1_190))
        // tout est passé
        #expect(prochain(29_000, etat(), memoire(etat(), envoyeIl: 5_000)) == nil)
        // une échéance qui tombe à l'instant même est passée
        #expect(prochain(28_200, etat(), nil) == nil)
    }

    private func prochainAvec(_ suivi: MemoireSuivi?) -> Date? {
        DecideurSuivi.prochainInstant(demande(), etat: etat(), attenteDepuis: nil, memoire: suivi, maintenant: maintenant)
    }

    @Test func aPendingRetryWakesAtItsResumeTime() {
        // premier envoi refusé : pas d'envoi réussi, la reprise est le seul réveil avant 7 h 50
        let sansEnvoi = MemoireSuivi(jeton: jeton, envoyeLe: nil, reprendreLe: maintenant.addingTimeInterval(30))
        #expect(prochainAvec(sansEnvoi) == maintenant.addingTimeInterval(30))
        // le battement tombe plus tard que la reprise : la reprise reste la plus proche
        #expect(prochainAvec(memoire(etat(), envoyeIl: 10, reprendreDans: 30)) == maintenant.addingTimeInterval(30))
    }

    @Test func aResumeTimeNotInTheFutureIsNotACandidate() {
        let sans = prochainAvec(memoire(etat(), envoyeIl: 10))
        #expect(sans == maintenant.addingTimeInterval(1_190))
        #expect(prochainAvec(memoire(etat(), envoyeIl: 10, reprendreDans: 0)) == sans)
        #expect(prochainAvec(memoire(etat(), envoyeIl: 10, reprendreDans: -1)) == sans)
    }

    @Test func aFinishedOrStoppedFollowIgnoresItsResumeTime() {
        #expect(prochainAvec(memoire(etat(), reprendreDans: 30, finie: true)) == nil)
        #expect(prochainAvec(memoire(etat(), reprendreDans: 30, arretee: true)) == nil)
    }

    // MARK: - après la réponse d'APNs

    @Test func transientRefusalsHoldForFifteenMinutes() throws {
        let courant = etat(calculeLe: maintenant.timeIntervalSince1970)
        let envoi = try #require(decide(demande(), courant, nil))
        let suivi = DecideurSuivi.apres(envoi, reponse: .passagere("TooManyRequests"), memoire: nil, jeton: jeton,
                                        maintenant: maintenant)
        #expect(suivi.reprendreLe == maintenant.addingTimeInterval(900))
        #expect(suivi.jeton == jeton)
        #expect(suivi.dernierEtat == nil)
        #expect(suivi.envoyeLe == nil)
        #expect(!suivi.finie && !suivi.arretee)
        #expect(decide(demande(), courant, suivi, a: maintenant.addingTimeInterval(899)) == nil)
        let reprise = decide(demande(), courant, suivi, a: maintenant.addingTimeInterval(900))
        #expect(reprise?.evenement == .update)
        #expect(reprise?.priorite == 10)
    }

    @Test func aDeadTokenStopsTheFollow() throws {
        let courant = etat(tache: 5)
        let envoi = try #require(decide(demande(), courant, memoire(etat())))
        for reponse in [ReponseAPNs.jetonInvalide("Unregistered"), .definitive("PayloadTooLarge")] {
            let suivi = DecideurSuivi.apres(envoi, reponse: reponse, memoire: memoire(etat()), jeton: jeton,
                                            maintenant: maintenant)
            #expect(suivi.arretee, "\(reponse)")
            #expect(!suivi.finie, "\(reponse)")
            #expect(decide(demande(), etat(tache: 6), suivi) == nil, "\(reponse)")
            #expect(DecideurSuivi.prochainInstant(demande(), etat: etat(), attenteDepuis: nil, memoire: suivi,
                                                  maintenant: maintenant) == nil, "\(reponse)")
        }
        let vierge = DecideurSuivi.apres(envoi, reponse: .jetonInvalide("BadDeviceToken"), memoire: nil, jeton: jeton,
                                         maintenant: maintenant)
        #expect(vierge.arretee)
        #expect(vierge.jeton == jeton)
    }

    @Test func anAcceptedEndClosesTheFollow() throws {
        let courant = etat(.fini, tache: 9, calculeLe: maintenant.timeIntervalSince1970)
        let fin = try #require(decide(demande(), courant, memoire(etat())))
        #expect(fin.evenement == .end)
        let suivi = DecideurSuivi.apres(fin, reponse: .acceptee, memoire: memoire(etat()), jeton: jeton,
                                        maintenant: maintenant)
        #expect(suivi.finie)
        #expect(!suivi.arretee)
        #expect(suivi.envoyeLe == maintenant)
        #expect(suivi.dernierEtat == etat(.fini, tache: 9, calculeLe: 0))
        #expect(decide(demande(), etat(tache: 1), suivi, a: maintenant.addingTimeInterval(5_000)) == nil)
    }

    @Test func anAcceptedUpdateRemembersTheStateAndTheTime() throws {
        let courant = etat(tache: 4, calculeLe: maintenant.timeIntervalSince1970)
        let envoi = try #require(decide(demande(), courant, memoire(etat(), reprendreDans: -5)))
        let suivi = DecideurSuivi.apres(envoi, reponse: .acceptee, memoire: memoire(etat(), reprendreDans: -5),
                                        jeton: jeton, maintenant: maintenant)
        #expect(!suivi.finie && !suivi.arretee)
        #expect(suivi.envoyeLe == maintenant)
        #expect(suivi.dernierEtat == etat(tache: 4, calculeLe: 0))
        #expect(suivi.reprendreLe == nil)
        // le même état, une minute plus tard : rien
        #expect(decide(demande(), courant, suivi, a: maintenant.addingTimeInterval(60)) == nil)
    }

    @Test func aMemoryOfAnotherTokenIsNotCarriedOver() throws {
        let envoi = try #require(decide(demande(), etat(tache: 5), nil))
        let ancienne = memoire(etat(), finie: true, arretee: true, jeton: "0011223344556677")
        let suivi = DecideurSuivi.apres(envoi, reponse: .passagere("TooManyRequests"), memoire: ancienne, jeton: jeton,
                                        maintenant: maintenant)
        #expect(suivi.jeton == jeton)
        #expect(!suivi.finie && !suivi.arretee)
        #expect(suivi.dernierEtat == nil)
        #expect(suivi.reprendreLe == maintenant.addingTimeInterval(900))
    }

    @Test func aKeyRefusalChangesNothingInTheMemory() throws {
        let courant = etat(tache: 5)
        let envoi = try #require(decide(demande(), courant, memoire(etat())))
        let avant = memoire(etat(), reprendreDans: -3)
        for reponse in [ReponseAPNs.authentification("ExpiredProviderToken"), .cle("InvalidProviderToken"),
                        .transport(-1004)] {
            let apres = DecideurSuivi.apres(envoi, reponse: reponse, memoire: avant, jeton: jeton, maintenant: maintenant)
            #expect(apres == avant, "\(reponse)")
            let vierge = DecideurSuivi.apres(envoi, reponse: reponse, memoire: nil, jeton: jeton, maintenant: maintenant)
            #expect(vierge == MemoireSuivi(jeton: jeton), "\(reponse)")
        }
    }
}
