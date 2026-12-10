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
}
