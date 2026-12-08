import Foundation
import JalonsCore
import JalonsSnapshot
import Testing
@testable import Jalons

/// Les types qui portent le jeton de l'Activité ne le montrent ni par `String(describing:)`, ni par l'interpolation, ni
/// par `dump`. Le jeton est inventé : 160 caractères hexadécimaux.
@Suite struct SuiviSansJetonTests {
    static let jeton = String(repeating: "c0ffee0123456789", count: 10)

    static func demande() -> DemandeSuivi {
        DemandeSuivi(jeton: jeton, feuille: "feuille-inventee", mac: "MAC-1", plan: "plan-invente.md",
                     debut: Date(timeIntervalSince1970: 1_700_000_000), environnement: .development, activite: "ACTIVITE-1")
    }

    static func memoire() -> MemoireSuivi {
        MemoireSuivi(jeton: jeton, dernierEtat: nil, envoyeLe: Date(timeIntervalSince1970: 1_700_000_000), reprendreLe: nil,
                     finie: false, arretee: false)
    }

    /// Les trois formes de texte d'une valeur.
    static func textes(_ valeur: Any) -> [String] {
        var dumped = ""
        dump(valeur, to: &dumped)
        return [String(describing: valeur), "\(valeur)", dumped]
    }

    static func contientLeJeton(_ valeur: Any) -> Bool {
        textes(valeur).contains { $0.contains(jeton) || $0.contains(String(jeton.prefix(32))) }
    }

    @Test func theTokenIsReallyThePropertyOfTheTypes() {
        #expect(Self.demande().jeton == Self.jeton)
        #expect(Self.demande().jeton.count == 160)
        #expect(Self.memoire().jeton == Self.jeton)
        // le témoin : la recherche trouve le jeton dans un texte où il est planté
        #expect(Self.contientLeJeton("x" + Self.jeton) == true)
    }

    @Test func aDemandeNeverShowsItsToken() {
        #expect(Self.contientLeJeton(Self.demande()) == false)
        #expect(Self.textes(Self.demande()).allSatisfy { !$0.isEmpty })
    }

    @Test func theMemoryNeverShowsItsToken() {
        #expect(Self.contientLeJeton(Self.memoire()) == false)
        #expect(Self.textes(Self.memoire()).allSatisfy { !$0.isEmpty })
    }

    @Test func aReadDemandeNeverShowsItsToken() {
        #expect(Self.contientLeJeton(LectureSuivi.lue(Self.demande())) == false)
        #expect(Self.contientLeJeton([LectureSuivi.lue(Self.demande())]) == false)
    }
}
