import Foundation
import JalonsSnapshot
import SwiftUI
import Testing
@testable import JalonsSignes

/// Le camembert d'une tâche en cours (demande de Djoko, 06/12/2026), le même sur le Mac et sur l'iPhone : la part pleine
/// part de midi et tourne dans le sens des aiguilles d'une montre sur la part des cases cochées ; VoiceOver dit « en
/// cours » et le pourcentage ; l'icône d'une tâche en cours le dessine avec la part qu'on lui donne.
@MainActor @Suite struct CamembertTests {
    private let cadre = CGRect(x: 0, y: 0, width: 100, height: 100)

    /// Un point à mi-rayon du disque, à `degres` de midi dans le sens des aiguilles d'une montre (y vers le bas).
    private func point(a degres: Double) -> CGPoint {
        let angle = degres * .pi / 180
        return CGPoint(x: cadre.midX + 25 * sin(angle), y: cadre.midY - 25 * cos(angle))
    }

    private func estPlein(_ part: Double, a degres: Double) -> Bool {
        PartDeCamembert(part: part).path(in: cadre).contains(point(a: degres))
    }

    @Test func nothingIsFilledAtZero() {
        for degres in [5.0, 90, 180, 270, 355] {
            #expect(!estPlein(0, a: degres), "\(degres)°")
        }
    }

    @Test func oneTenthFillsTheFirstThirtySixDegreesFromNoonClockwise() {
        #expect(estPlein(0.1, a: 18))
        #expect(!estPlein(0.1, a: 54))
        // Juste avant midi : la part tourne dans le sens des aiguilles d'une montre, pas dans l'autre.
        #expect(!estPlein(0.1, a: 342))
    }

    @Test func nineTenthsLeaveOnlyTheLastThirtySixDegreesBeforeNoonEmpty() {
        for degres in [18.0, 180, 306] {
            #expect(estPlein(0.9, a: degres), "\(degres)°")
        }
        #expect(!estPlein(0.9, a: 342))
    }

    @Test func tenTenthsFillTheWholeDisc() {
        for degres in [18.0, 180, 342] {
            #expect(estPlein(1, a: degres), "\(degres)°")
        }
    }

    @Test func voiceOverSaysInProgressAndThePercentage() {
        #expect(CamembertDeTache.libelle == "en cours")
        #expect(CamembertDeTache(part: 0.9).valeurDite == "90\u{202F}%")
        #expect(CamembertDeTache(part: 0.1).valeurDite == "10\u{202F}%")
    }

    /// Le branchement : seule une tâche en cours dessine le camembert, avec la part reçue ; les autres gardent le symbole
    /// de la table.
    @Test func onlyATaskInProgressDrawsThePieOfItsShare() {
        #expect(IconeDeTache(.inProgress, part: 0.9).forme == .camembert(0.9))
        #expect(IconeDeTache(.inProgress, part: 0.1).forme == .camembert(0.1))
        #expect(IconeDeTache(.done, part: 1).forme == .symbole("checkmark.circle.fill"))
        #expect(IconeDeTache(.todo, part: 0).forme == .symbole("circle"))
        #expect(IconeDeTache(.deferred, part: 0).forme == .symbole("arrow.down.right.circle"))
    }
}
