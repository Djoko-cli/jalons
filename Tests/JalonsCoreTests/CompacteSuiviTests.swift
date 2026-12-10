import Foundation
import JalonsSnapshot
import Testing
@testable import JalonsCore

/// Ce que montre la Dynamic Island compacte à droite (G6) : une attente ancienne porte le triangle, comme l'état en cours.
@Suite struct CompacteSuiviTests {
    @Test func anOldWaitCarriesTheWarningTriangleInsteadOfItsSign() {
        #expect(Suivi.compacte(etape: .attend, ancienne: true) == .triangle)
        #expect(Suivi.compacte(etape: .attend, ancienne: false) == .signeDeLigne)
    }

    @Test func aRunningPlanCarriesTheTriangleAndTheOrangeWhenOld() {
        #expect(Suivi.compacte(etape: .enCours, ancienne: false) == .compteur(triangle: false, orange: false))
        #expect(Suivi.compacte(etape: .enCours, ancienne: true) == .compteur(triangle: true, orange: true))
        #expect(Suivi.compacte(etape: .arrete, ancienne: true) == .compteur(triangle: true, orange: true))
    }

    @Test func otherEndStatesKeepTheirOwnSign() {
        for etape in [EtatSuivi.Etape.fini, .introuvable] {
            #expect(Suivi.compacte(etape: etape, ancienne: true) == .signeDeLigne)
            #expect(Suivi.compacte(etape: etape, ancienne: false) == .signeDeLigne)
        }
    }

    /// G10 : l'heure du Mac de l'Activité est la forme commune, avec la date un autre jour (fuseau Asia/Tokyo).
    @Test func theMacTimeOfAnActivityCarriesItsDateAnotherDay() throws {
        let tokyo = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let calcule = Date(timeIntervalSince1970: 1_796_750_116)
        let etat = EtatSuivi(etape: .enCours, phase: 6, plan: "a", tache: 1, taches: 2, titreTache: "T", cochees: 1, cases: 4,
                             calculeLe: calcule.timeIntervalSince1970)
        let memeJour = Suivi.heureDuMac(etat, maintenant: calcule.addingTimeInterval(60), fuseau: tokyo)
        #expect(memeJour == Wording.heureDatee(calcule, maintenant: calcule, fuseau: tokyo))
        #expect(!memeJour.contains("à"))
        let lendemain = Suivi.heureDuMac(etat, maintenant: calcule.addingTimeInterval(86_400), fuseau: tokyo)
        #expect(lendemain == Wording.heureDatee(calcule, maintenant: calcule.addingTimeInterval(86_400), fuseau: tokyo))
        #expect(lendemain.contains(" à "))
    }
}
