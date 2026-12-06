import Foundation
import Testing
@testable import JalonsLecture

@Suite struct EtatZoneTests {
    @Test func applyingModificationsAndDeletionsKeepsTheZone() {
        let a = Temoin.feuille("F-A", publieLe: Temoin.date(12, 4, 10, 0))
        let w = Temoin.attenteLue("W-1", feuille: "F-A")
        var etat = EtatZone()
        etat.appliquer(modifies: [.feuille(a), .attente(w)], supprimes: [])
        #expect(etat.feuilles == ["F-A": a])
        #expect(etat.attentes == ["W-1": w])

        var plusRecente = a
        plusRecente.publieLe = Temoin.date(12, 4, 11, 0)
        etat.appliquer(modifies: [.feuille(plusRecente)], supprimes: ["W-1"])
        #expect(etat.feuilles == ["F-A": plusRecente])
        #expect(etat.attentes.isEmpty)
    }

    @Test func aDeletionOfAnUnknownNameChangesNothing() {
        var etat = Temoin.etat([Temoin.feuille("F-A")], attentes: [Temoin.attenteLue("W-1", feuille: "F-A")])
        let avant = etat
        #expect(avant.feuilles.count == 1)
        etat.appliquer(modifies: [], supprimes: ["inconnu"])
        #expect(etat == avant)
    }

    @Test func clearingEmptiesTheZone() {
        var etat = Temoin.etat([Temoin.feuille("F-A")], attentes: [Temoin.attenteLue("W-1", feuille: "F-A")])
        etat.vider()
        #expect(etat == EtatZone())
    }

    @Test func theStateSurvivesItsCodableRoundTrip() throws {
        let etat = Temoin.etat([Temoin.feuille("F-A"), Temoin.feuille("F-B", mac: "MAC-2")],
                               attentes: [Temoin.attenteLue("W-1", feuille: "F-A")])
        let relu = try JSONDecoder().decode(EtatZone.self, from: JSONEncoder().encode(etat))
        #expect(relu == etat)
        #expect(relu.feuilles.count == 2)
        #expect(relu.attentes.count == 1)
    }
}
