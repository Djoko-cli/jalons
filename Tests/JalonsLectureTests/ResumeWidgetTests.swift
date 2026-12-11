import Foundation
import JalonsSnapshot
import Testing
@testable import JalonsLecture

@Suite struct ResumeWidgetTests {
    static let maintenant = Temoin.date(12, 4, 17, 5)

    func resume(_ etat: EtatZone, lien: Lien = .lu(ResumeWidgetTests.maintenant),
                maintenant: Date = ResumeWidgetTests.maintenant) -> ResumeWidget {
        Lecture.resumeWidget(etat, lien: lien, maintenant: maintenant, fuseau: Temoin.fuseau)
    }

    /// Une feuille publiée à 16:05, une heure avant `maintenant`.
    func unique(_ publieLe: Date = Temoin.date(12, 4, 16, 5), instantane: RoadmapSnapshot = Temoin.instantane()) -> EtatZone {
        Temoin.etat([Temoin.feuille("F-0", publieLe: publieLe, instantane: instantane)])
    }

    @Test func theMainRoadmapIsTheFirstLineOfTheList() throws {
        let etat = Temoin.etat([
            Temoin.feuille("F-1", instantane: Temoin.instantane(cle: "cle-1", rang: 1, titre: "Bêta", resume: "R1")),
            Temoin.feuille("F-0", instantane: Temoin.instantane(cle: "cle-0", rang: 0, titre: "Alpha", progression: 0.5, resume: "R0")),
        ])
        let principale = try #require(resume(etat).principale)
        #expect(principale == PrincipaleWidget(nom: "F-0", titre: "Alpha", etat: .lisible(resume: "R0", avancement: 0.5, finie: false)))
    }

    @Test func theRingCenterFollowsItsOrder() {
        let courante = Temoin.phase(.current, numero: 3)
        let finie = Temoin.phase(.done, numero: 1)
        let cas: [(String, EtatZone, CentreAnneau)] = [
            ("attentes avant tout", Temoin.etat([Temoin.feuille("F-0", instantane: Temoin.instantane(phases: [courante], sessions: .incomplete))],
                                                attentes: [Temoin.attenteLue("A-1", feuille: "F-0")]), .attentes(1)),
            ("avertissement avant la phase", unique(instantane: Temoin.instantane(phases: [courante], sessions: .incomplete)), .avertissement),
            ("avertissement avant finie", unique(instantane: Temoin.instantane(phases: [finie], sessions: .incomplete)), .avertissement),
            ("finie avant aucun", unique(instantane: Temoin.instantane(phases: [finie])), .finie),
            ("phase courante", unique(instantane: Temoin.instantane(phases: [courante])), .phase(3)),
            // Plusieurs phases en cours : le numéro est celui de la courante, la première, comme le résumé du Mac.
            ("deux phases en cours", unique(instantane: Temoin.instantane(phases: [finie, Temoin.phase(.current, numero: 2), courante])),
             .phase(2)),
            ("aucun", unique(instantane: Temoin.instantane(phases: [Temoin.phase(.upcoming)])), .aucun),
            ("principale en échec", unique(instantane: Temoin.instantane(failure: "Échec", phases: [courante])), .avertissement),
            ("deux Mac", Temoin.etat([Temoin.feuille("F-0", mac: "MAC-1", instantane: Temoin.instantane(phases: [courante])),
                                      Temoin.feuille("F-1", mac: "MAC-2", instantane: Temoin.instantane(phases: [courante]))]), .avertissement),
        ]
        for (nom, etat, attendu) in cas {
            #expect(resume(etat).centre == attendu, Comment(rawValue: nom))
        }
    }

    @Test func waitsAreCountedAndTheTwoMostRecentListed() throws {
        let etat = Temoin.etat([Temoin.feuille("F-0")], attentes: [
            Temoin.attenteLue("A-a", feuille: "F-0", depuis: Temoin.date(12, 4, 10, 0)),
            Temoin.attenteLue("A-b", feuille: "F-absente", depuis: Temoin.date(12, 4, 12, 0)),
            Temoin.attenteLue("A-c", feuille: "F-0", depuis: Temoin.date(12, 4, 14, 0)),
        ])
        let widget = resume(etat)
        #expect(widget.ligneAttentes == .nombre(3))
        #expect(widget.centre == .attentes(3))
        #expect(widget.attentes.map(\.id) == ["A-c", "A-b"])
        let premiere = try #require(widget.attentes.first)
        #expect(premiere.feuille == "F-0")
        #expect(premiere.titreFeuille == "Feuille inventée")
        #expect(premiere.question == "Question inventée ?")
        #expect(premiere.depuis == Temoin.date(12, 4, 14, 0))
    }

    @Test func eachWaitKeepsItsOwnSinceDate() {
        let tot = Temoin.date(12, 4, 9, 30)
        let tard = Temoin.date(12, 4, 15, 45)
        let etat = Temoin.etat([Temoin.feuille("F-0")], attentes: [
            Temoin.attenteLue("A-tot", feuille: "F-0", depuis: tot),
            Temoin.attenteLue("A-tard", feuille: "F-0", depuis: tard),
        ])
        let attentes = resume(etat).attentes
        #expect(attentes.map(\.id) == ["A-tard", "A-tot"])
        #expect(attentes.map(\.depuis) == [tard, tot])
    }

    @Test func equalAgesFallBackToTheName() {
        let depuis = Temoin.date(12, 4, 14, 0)
        let etat = Temoin.etat([Temoin.feuille("F-0")], attentes: ["A-b", "A-c", "A-a"].map {
            Temoin.attenteLue($0, feuille: "F-0", depuis: depuis)
        })
        #expect(resume(etat).attentes.map(\.id) == ["A-a", "A-b"])
    }

    @Test func aReviewWaitShowsTheGlasses() throws {
        let revue = Temoin.attente("A-1", kind: .review)
        let question = Temoin.attente("A-1", kind: .question)
        let cas: [(String, RoadmapSnapshot, Bool)] = [
            ("relecture d'un plan", Temoin.instantane(phases: [Temoin.phase(.current, plans: [Temoin.plan(waits: [revue])])]), true),
            ("relecture de la feuille", Temoin.instantane(attentes: [revue]), true),
            ("question de la feuille", Temoin.instantane(attentes: [question]), false),
            ("attente inconnue de l'instantané", Temoin.instantane(attentes: [Temoin.attente("A-autre", kind: .review)]), false),
        ]
        for (nom, instantane, attendu) in cas {
            let etat = Temoin.etat([Temoin.feuille("F-0", instantane: instantane)], attentes: [Temoin.attenteLue("A-1", feuille: "F-0")])
            let attente = try #require(resume(etat).attentes.first, Comment(rawValue: nom))
            #expect(attente.relecture == attendu, Comment(rawValue: nom))
            #expect(resume(etat).queDesRelectures == attendu, Comment(rawValue: nom))
        }
        // Le glyphe du Mac : les lunettes seulement si toutes les attentes sont des relectures, quel qu'en soit le nombre.
        func etatDe(_ genres: [WaitKind]) -> EtatZone {
            let noms = genres.indices.map { "A-\($0 + 1)" }
            let attentes = zip(noms, genres).map { Temoin.attente($0, kind: $1) }
            return Temoin.etat([Temoin.feuille("F-0", instantane: Temoin.instantane(attentes: attentes))],
                               attentes: noms.map { Temoin.attenteLue($0, feuille: "F-0") })
        }
        #expect(resume(etatDe([.review, .review, .review])).queDesRelectures, "trois relectures")
        #expect(!resume(etatDe([.review, .review, .question])).queDesRelectures, "deux relectures et une question")
        #expect(!resume(unique()).queDesRelectures, "aucune attente")
    }

    @Test func nothingWaitsOnlyWhenEverySessionIsRead() {
        #expect(resume(unique()).ligneAttentes == .rien)
        #expect(resume(unique(instantane: Temoin.instantane(sessions: .incomplete))).ligneAttentes == .sessionsInconnues)
        let avecAttente = Temoin.etat([Temoin.feuille("F-0", instantane: Temoin.instantane(sessions: .incomplete))],
                                      attentes: [Temoin.attenteLue("A-1", feuille: "F-0")])
        #expect(resume(avecAttente).ligneAttentes == .nombre(1))
    }

    @Test func aPublicationOlderThanAnHourWarns() {
        let publication = Temoin.date(12, 4, 16, 5)
        let ancienne = resume(unique(publication), maintenant: publication.addingTimeInterval(3_601))
        #expect(ancienne.heure == HeureWidget(texte: "publié à 16:05", avertit: true))
        #expect(ancienne.avertit)
        let limite = resume(unique(publication), maintenant: publication.addingTimeInterval(3_600))
        #expect(limite.heure == HeureWidget(texte: "à 16:05", avertit: false))
        #expect(!limite.avertit)
    }

    @Test func aPublicationInTheFutureIsFresh() {
        // Plus d'une heure d'avance : la valeur absolue de l'écart la ferait passer pour ancienne.
        let widget = resume(unique(Temoin.date(12, 4, 18, 35)))
        #expect(widget.heure == HeureWidget(texte: "à 18:35", avertit: false))
        #expect(!widget.avertit)
    }

    @Test func anotherDayShowsTheDate() {
        let recente = resume(unique(Temoin.date(12, 4, 23, 50)), maintenant: Temoin.date(12, 5, 0, 10))
        #expect(recente.heure == HeureWidget(texte: "le 4 déc. à 23:50", avertit: false))
        let ancienne = resume(unique(Temoin.date(12, 4, 16, 5)), maintenant: Temoin.date(12, 5, 10, 0))
        #expect(ancienne.heure == HeureWidget(texte: "publié le 4 déc. à 16:05", avertit: true))
    }

    @Test func noPublicationMeansNoHour() {
        let widget = resume(EtatZone())
        #expect(widget.heure == nil)
        #expect(widget.principale == nil)
        #expect(widget.centre == .aucun)
        #expect(widget.changements.isEmpty)
    }

    @Test func aFailedMainRoadmapIsSaidNotZero() throws {
        let echec = resume(unique(instantane: Temoin.instantane(failure: "Spec introuvable")))
        let principale = try #require(echec.principale)
        #expect(principale.etat == .echec("Spec introuvable"))
        #expect(echec.avertit)
        #expect(TexteWidget.principale(principale) == "Feuille inventée · en échec")

        let recente = resume(Temoin.etat([Temoin.feuille("F-0", format: 2, json: #"{"title":"Atelier"}"#)]))
        #expect(recente.principale?.etat == .formatPlusRecent)
        #expect(recente.avertit)
        #expect(recente.principale.map(TexteWidget.principale) == "Atelier · format plus récent")

        let illisible = resume(Temoin.etat([Temoin.feuille("F-0", json: #"{"title":"Atelier"}"#)]))
        #expect(illisible.principale?.etat == .illisible)
        #expect(illisible.avertit)
        #expect(illisible.principale.map(TexteWidget.principale) == "Atelier · illisible")
    }

    @Test func twoMacsWarn() {
        let etat = Temoin.etat([Temoin.feuille("F-0", mac: "MAC-1"), Temoin.feuille("F-1", mac: "MAC-2")])
        #expect(resume(etat).avertit)
        #expect(!resume(Temoin.etat([Temoin.feuille("F-0"), Temoin.feuille("F-1")])).avertit)
    }

    @Test func theTurningPointsAreTheOldHourAndMidnight() throws {
        let publication = Temoin.date(12, 4, 16, 30)
        let minuit = Temoin.date(12, 5, 0, 0)
        #expect(resume(unique(publication)).changements == [publication.addingTimeInterval(3_601), minuit])
        // Le seuil est strict : le point de bascule est la première seconde où l'heure devient ancienne.
        let bascule = try #require(resume(unique(publication)).changements.first)
        #expect(resume(unique(publication), maintenant: bascule).heure?.avertit == true)
        #expect(resume(unique(publication), maintenant: bascule.addingTimeInterval(-1)).heure?.avertit == false)
        #expect(resume(unique(publication), maintenant: Temoin.date(12, 4, 17, 35)).changements == [minuit])
        // Une publication de la veille s'affiche avec sa date : plus de minuit à attendre.
        let veille = Temoin.date(12, 4, 23, 50)
        #expect(resume(unique(veille), maintenant: Temoin.date(12, 5, 0, 10)).changements == [Temoin.date(12, 5, 0, 50).addingTimeInterval(1)])
    }

    @Test func anUnreachableICloudWarns() {
        let injoignable = resume(unique(), lien: .injoignable(depuis: ResumeWidgetTests.maintenant))
        #expect(injoignable.avertit)
        #expect(injoignable.centre == .avertissement)
        #expect(resume(unique(), lien: .compteAbsent).avertit)
        #expect(!resume(unique()).avertit)
    }

    /// Chaque triangle a sa cause : la vue le pose sur la ligne de cette cause, et sur elle seule.
    @Test func eachWarningSitsOnItsCause() {
        let ancienne = Temoin.date(12, 4, 15, 55)
        let cas: [(String, ResumeWidget, CausesAvertissement)] = [
            ("sessions illisibles", resume(unique(instantane: Temoin.instantane(sessions: .incomplete))),
             CausesAvertissement(heure: false, sessions: true, principale: false)),
            ("deux Mac", resume(Temoin.etat([Temoin.feuille("F-0", mac: "MAC-1"), Temoin.feuille("F-1", mac: "MAC-2")])),
             CausesAvertissement(heure: false, sessions: false, principale: true)),
            ("principale en échec", resume(unique(instantane: Temoin.instantane(failure: "Spec introuvable"))),
             CausesAvertissement(heure: false, sessions: false, principale: true)),
            ("publication de plus d'une heure", resume(unique(ancienne)),
             CausesAvertissement(heure: true, sessions: false, principale: false)),
            ("lien injoignable", resume(unique(), lien: .injoignable(depuis: ResumeWidgetTests.maintenant)),
             CausesAvertissement(heure: true, sessions: false, principale: false)),
            ("compte absent", resume(unique(), lien: .compteAbsent),
             CausesAvertissement(heure: true, sessions: false, principale: false)),
            ("aucun défaut", resume(unique()),
             CausesAvertissement(heure: false, sessions: false, principale: false)),
        ]
        for (nom, widget, attendues) in cas {
            #expect(widget.causes == attendues, "\(nom)")
            #expect(widget.avertit == (widget.causes.heure || widget.causes.sessions || widget.causes.principale), "\(nom)")
        }
    }

    @Test func withoutWaitsTheOtherRoadmapsAreListed() {
        let etat = Temoin.etat([
            Temoin.feuille("F-0", instantane: Temoin.instantane(rang: 0, titre: "T0")),
            Temoin.feuille("F-1", instantane: Temoin.instantane(rang: 1, titre: "T1", failure: "Échec")),
            Temoin.feuille("F-2", instantane: Temoin.instantane(rang: 2, titre: "T2", progression: 0.75, resume: "R2")),
            Temoin.feuille("F-3", instantane: Temoin.instantane(rang: 3, titre: "T3")),
            Temoin.feuille("F-4", instantane: Temoin.instantane(rang: 4, titre: "T4")),
            Temoin.feuille("F-5", instantane: Temoin.instantane(rang: 5, titre: "T5")),
            Temoin.feuille("F-6", json: "{}"),
        ])
        let autres = resume(etat).autres
        #expect(autres.map(\.titre) == ["T2", "T3", "T4"])
        #expect(autres.first == AutreFeuilleWidget(id: "F-2", titre: "T2", resume: "R2", avancement: 0.75, finie: false))
    }

    @Test func theEmptyStatesHaveTheirOwnTexts() {
        let textes = [RaisonVide.premiereLecture, .compteAbsent, .injoignable, .rienPublie].map(TexteWidget.vide)
        #expect(textes == ["Ouvrez Jalons", "Compte iCloud absent", "iCloud injoignable", "Rien de publié par le Mac"])
        #expect(Set(textes).count == 4)
        #expect(resume(EtatZone(), lien: .compteAbsent).vide == .compteAbsent)
        #expect(resume(unique()).vide == nil)
    }

    @Test func theWaitLineTexts() {
        #expect(TexteWidget.attentes(.nombre(1)) == "1 plan vous attend")
        #expect(TexteWidget.attentes(.nombre(2)) == "2 plans vous attendent")
        #expect(TexteWidget.attentes(.rien) == "Rien ne vous attend")
        #expect(TexteWidget.attentes(.sessionsInconnues) == "Sessions : état inconnu")
        #expect(TexteWidget.attentes(.nombre(1), courte: true) == "1 plan en attente")
        #expect(TexteWidget.attentes(.nombre(3), courte: true) == "3 plans en attente")
        #expect(TexteWidget.attentes(.rien, courte: true) == "Rien ne vous attend")
        #expect(TexteWidget.attentes(.sessionsInconnues, courte: true) == "Sessions : état inconnu")
    }

    @Test func aReadableMainRoadmapSaysTitleAndMacSummary() throws {
        let widget = resume(unique(instantane: Temoin.instantane(titre: "Atelier", resume: "Phase 3 · 42 %")))
        #expect(try TexteWidget.principale(#require(widget.principale)) == "Atelier · Phase 3 · 42 %")
    }
}
