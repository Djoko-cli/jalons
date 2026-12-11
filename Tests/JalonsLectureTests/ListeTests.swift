import Foundation
import JalonsCore
import JalonsSnapshot
import Testing
@testable import JalonsLecture

@Suite struct ListeTests {
    static let maintenant = Temoin.date(12, 4, 17, 5)

    func liste(_ etat: EtatZone, lien: Lien = .lu(ListeTests.maintenant), maintenant: Date = ListeTests.maintenant) -> Liste {
        Lecture.liste(etat, lien: lien, maintenant: maintenant, fuseau: Temoin.fuseau)
    }

    func pied(_ publieLe: Date?, lien: Lien = .lu(ListeTests.maintenant), maintenant: Date = ListeTests.maintenant) -> Pied {
        Lecture.pied(publieLe: publieLe, lien: lien, maintenant: maintenant, fuseau: Temoin.fuseau)
    }

    /// Les lignes du premier groupe, ou un échec (jamais un accès sans garde).
    func lignes(_ liste: Liste) throws -> [LigneFeuille] {
        try #require(liste.groupes.first).lignes
    }

    @Test func thePrincipalComesFirstThenTheMenuOrder() throws {
        let etat = Temoin.etat([2, 0, 1].map { rang in
            Temoin.feuille("F-\(rang)", instantane: Temoin.instantane(cle: "cle-\(rang)", rang: rang, titre: "Feuille \(rang)"))
        })
        #expect(try lignes(liste(etat)).map(\.titre) == ["Feuille 0", "Feuille 1", "Feuille 2"])
    }

    @Test func sameRankFallsBackToTheTitleAndUnreadableComesLast() throws {
        let etat = Temoin.etat([
            Temoin.feuille("F-3", json: "{}"),
            Temoin.feuille("F-2", instantane: Temoin.instantane(rang: 0, titre: "Bêta")),
            Temoin.feuille("F-1", instantane: Temoin.instantane(rang: 0, titre: "Alpha")),
            Temoin.feuille("F-0", json: "{}"),
        ])
        #expect(try lignes(liste(etat)).map(\.id) == ["F-1", "F-2", "F-0", "F-3"])
    }

    @Test func aLineSaysTheMacSummaryAndProgress() throws {
        let etat = Temoin.etat([Temoin.feuille("F-A", instantane: Temoin.instantane(
            titre: "Titre du Mac", progression: 0.4, resume: "2 tâches sur 5"))])
        let ligne = try #require(try lignes(liste(etat)).first)
        #expect(ligne.titre == "Titre du Mac")
        #expect(ligne.id == "F-A")
        #expect(ligne.ouvrable)
        #expect(ligne.publieLe == Temoin.date(12, 4, 16, 5))
        #expect(ligne.contenu == .lisible(resume: "2 tâches sur 5", avancement: 0.4, finie: false, attend: false))
    }

    @Test func aWaitingPlanLightsThePurpleDot() throws {
        let etat = Temoin.etat([
            Temoin.feuille("F-0", instantane: Temoin.instantane(rang: 0, phases: [Temoin.phase(.current, plans: [Temoin.plan(waits: [Temoin.attente("a")])])])),
            Temoin.feuille("F-1", instantane: Temoin.instantane(rang: 1, attentes: [Temoin.attente("b")])),
            Temoin.feuille("F-2", instantane: Temoin.instantane(rang: 2, renvoi: Temoin.renvoi())),
            Temoin.feuille("F-3", instantane: Temoin.instantane(rang: 3, phases: [Temoin.phase(.current, plans: [Temoin.plan()])])),
        ])
        #expect(try lignes(liste(etat)).map(\.contenu.attend) == [true, true, false, false])
    }

    @Test func aFinishedRoadmapIsFinished() throws {
        func finie(_ phases: [PhaseSnapshot]) throws -> Bool? {
            let etat = Temoin.etat([Temoin.feuille("F-A", instantane: Temoin.instantane(phases: phases))])
            guard case .lisible(_, _, let finie, _) = try #require(try lignes(liste(etat)).first).contenu else { return nil }
            return finie
        }
        #expect(try finie([Temoin.phase(.done), Temoin.phase(.done)]) == true)
        #expect(try finie([Temoin.phase(.done), Temoin.phase(.current)]) == false)
        #expect(try finie([Temoin.phase(.done), Temoin.phase(.upcoming)]) == false)
        #expect(try finie([]) == false)
    }

    @Test func aFailedRoadmapShowsItsFailureNotZero() throws {
        let etat = Temoin.etat([
            Temoin.feuille("F-0", instantane: Temoin.instantane(rang: 0, failure: "Spec illisible (inventé)", progression: 0,
                                                                resume: "", attentes: [Temoin.attente("a")])),
            Temoin.feuille("F-1", instantane: Temoin.instantane(rang: 1, failure: "Spec illisible (inventé)", progression: 0, resume: "")),
        ])
        let lignes = try lignes(liste(etat))
        #expect(lignes.map(\.contenu) == [.echec("Spec illisible (inventé)", attend: true), .echec("Spec illisible (inventé)", attend: false)])
        #expect(lignes.allSatisfy { $0.ouvrable })
    }

    @Test func aNewerFormatAsksToUpdateTheApp() throws {
        let etat = Temoin.etat([
            Temoin.feuille("F-0", format: 2, json: "{}"),
            Temoin.feuille("F-1", json: #"{"format":2,"title":"Titre inventé"}"#),
        ])
        let lignes = try lignes(liste(etat))
        #expect(lignes.map(\.contenu) == [.formatPlusRecent(2), .formatPlusRecent(2)])
        #expect(lignes.allSatisfy { !$0.ouvrable })
    }

    @Test func anUnreadableSnapshotIsSaid() throws {
        let etat = Temoin.etat([
            Temoin.feuille("F-0", json: "{}"),
            Temoin.feuille("F-1", json: #"{"format":1,"title":"Titre inventé"}"#),
            Temoin.feuille("F-2", json: "pas du JSON"),
        ])
        let lignes = try lignes(liste(etat))
        #expect(lignes.map(\.contenu) == [.illisible, .illisible, .illisible])
        #expect(lignes.map(\.titre) == ["Feuille illisible", "Titre inventé", "Feuille illisible"])
        #expect(lignes.allSatisfy { !$0.ouvrable })
    }

    @Test func twoMacsAreGroupedAndSaid() throws {
        let deux = liste(Temoin.etat([
            Temoin.feuille("F-A", mac: "MAC-1", publieLe: Temoin.date(12, 4, 15, 0)),
            Temoin.feuille("F-B", mac: "MAC-2", publieLe: Temoin.date(12, 4, 16, 0)),
        ]))
        #expect(deux.deuxMac)
        #expect(deux.groupes.map(\.mac) == ["MAC-2", "MAC-1"])
        let un = liste(Temoin.etat([Temoin.feuille("F-A"), Temoin.feuille("F-B", instantane: Temoin.instantane(cle: "cle-2", rang: 1))]))
        #expect(!un.deuxMac)
        #expect(un.groupes.count == 1)
    }

    @Test func twoMacsWithTheSameKeyStayApart() throws {
        let memeCle = Temoin.instantane(cle: "cle-commune")
        let resultat = liste(Temoin.etat([
            Temoin.feuille("F-MAC-1-cle", mac: "MAC-1", instantane: memeCle),
            Temoin.feuille("F-MAC-2-cle", mac: "MAC-2", instantane: memeCle),
        ]))
        #expect(resultat.groupes.count == 2)
        #expect(resultat.groupes.allSatisfy { $0.lignes.count == 1 })
        #expect(Set(resultat.groupes.flatMap(\.lignes).map(\.id)) == ["F-MAC-1-cle", "F-MAC-2-cle"])
    }

    @Test func aWaitWithoutAReadableRoadmapIsListed() throws {
        let depuis = Self.maintenant.addingTimeInterval(-2 * 3_600)
        let etat = Temoin.etat(
            [Temoin.feuille("F-ok"), Temoin.feuille("F-neuve", format: 2, json: "{}"), Temoin.feuille("F-cassee", json: "{}")],
            attentes: [
                Temoin.attenteLue("W-ok", feuille: "F-ok"),
                Temoin.attenteLue("W-neuve", feuille: "F-neuve", depuis: depuis),
                Temoin.attenteLue("W-cassee", feuille: "F-cassee"),
                Temoin.attenteLue("W-manque", feuille: "F-manque"),
            ])
        let sansFrise = liste(etat).attentesSansFrise
        #expect(Set(sansFrise.map(\.id)) == ["W-neuve", "W-cassee", "W-manque"])
        let neuve = try #require(sansFrise.first { $0.id == "W-neuve" })
        #expect(neuve.enTete == "Vous attend depuis 2 h")
        #expect(neuve.question == "Question inventée ?")
        #expect(neuve.titreFeuille == "Feuille inventée")
    }

    @Test func onlyWaitsAndNoRoadmapSaysNoRoadmap() {
        let resultat = liste(Temoin.etat(attentes: [Temoin.attenteLue("W-1", feuille: "F-manque")]))
        #expect(resultat.groupes.isEmpty)
        #expect(resultat.vide == nil)
        #expect(resultat.pied == Pied(texte: "Aucune feuille publiée par le Mac", avertit: true))
    }

    @Test func everyEmptyReasonHasItsOwnState() {
        let attendu: [(Lien, RaisonVide)] = [
            (.jamaisLu, .premiereLecture), (.compteAbsent, .compteAbsent), (.injoignable(depuis: Self.maintenant), .injoignable),
            (.lu(Self.maintenant), .rienPublie), (.zoneAbsente, .rienPublie),
        ]
        for (lien, raison) in attendu {
            #expect(liste(EtatZone(), lien: lien).vide == raison, "état vide, \(lien)")
            #expect(liste(Temoin.etat([Temoin.feuille("F-A")]), lien: lien).vide == nil, "une ligne, \(lien)")
            #expect(liste(Temoin.etat(attentes: [Temoin.attenteLue("W-1", feuille: "F-manque")]), lien: lien).vide == nil,
                    "une attente sans frise, \(lien)")
        }
    }

    @Test func aPublicationOlderThanAnHourIsAWarning() {
        let publieLe = Temoin.date(12, 4, 16, 5)
        let vieille = pied(publieLe, maintenant: Temoin.date(12, 4, 17, 6))
        #expect(vieille == Pied(texte: "Le Mac n'a rien publié depuis 1 h, dernière publication à 16:05", avertit: true))
        let fraiche = pied(publieLe, maintenant: Temoin.date(12, 4, 17, 4))
        #expect(fraiche == Pied(texte: "Mis à jour par le Mac à 16:05", avertit: false))
        let autreJour = pied(publieLe, maintenant: Temoin.date(12, 5, 19, 5))
        #expect(autreJour == Pied(texte: "Le Mac n'a rien publié depuis 1 j, dernière publication le 4 déc. à 16:05", avertit: true))
        let sur = liste(Temoin.etat([Temoin.feuille("F-A", publieLe: publieLe)]), maintenant: Temoin.date(12, 4, 17, 6))
        #expect(sur.pied == vieille)
        #expect(sur.groupes.first?.pied == vieille)
    }

    @Test func aPublicationInTheFutureIsFresh() {
        let futur = pied(Temoin.date(12, 4, 19, 10), maintenant: Temoin.date(12, 4, 17, 5))
        #expect(futur == Pied(texte: "Mis à jour par le Mac à 19:10", avertit: false))
    }

    @Test func justAfterMidnightSaysTheDay() {
        let minuit = pied(Temoin.date(12, 5, 23, 55), maintenant: Temoin.date(12, 6, 0, 10))
        #expect(minuit == Pied(texte: "Mis à jour par le Mac le 5 déc. à 23:55", avertit: false))
    }

    @Test func unreachableAndMissingAccountAreSaidInOrange() {
        let publieLe = Temoin.date(12, 4, 16, 30)
        let injoignable = pied(publieLe, lien: .injoignable(depuis: Self.maintenant))
        #expect(injoignable == Pied(texte: "Mis à jour par le Mac à 16:30 · iCloud injoignable", avertit: true))
        let absent = pied(publieLe, lien: .compteAbsent)
        #expect(absent == Pied(texte: "Mis à jour par le Mac à 16:30 · compte iCloud absent", avertit: true))
        for lien in [Lien.jamaisLu, .lu(Self.maintenant), .zoneAbsente] {
            #expect(pied(publieLe, lien: lien) == Pied(texte: "Mis à jour par le Mac à 16:30", avertit: false), "\(lien)")
        }
    }

    @Test func noPublicationHasAnEmptyFooter() {
        #expect(pied(nil) == Pied(texte: "", avertit: false))
        #expect(liste(EtatZone()).pied == Pied(texte: "", avertit: false))
    }

    @Test func incompleteSessionsAreSaidOnTheList() {
        let lues = liste(Temoin.etat([Temoin.feuille("F-A")]))
        #expect(!lues.sessionsIllisibles)
        let incompletes = liste(Temoin.etat([
            Temoin.feuille("F-A"),
            Temoin.feuille("F-B", instantane: Temoin.instantane(cle: "cle-2", rang: 1, sessions: .incomplete)),
        ]))
        #expect(incompletes.sessionsIllisibles)
    }
}
