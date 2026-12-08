import Foundation
import Testing
import JalonsSnapshot

/// Le contrat de l'Activité : l'état que le Mac envoie, la demande que l'iPhone dépose. Valeurs inventées.
@Suite struct SuiviTests {
    private let exemple = EtatSuivi(etape: .enCours, phase: 6, plan: "a", tache: 5, taches: 9,
                                    titreTache: "Tâche inventée cinq", cochees: 8, cases: 11, calculeLe: 1_796_750_116)

    @Test func anEtatSuiviRoundTripsWithTheDefaultCoders() throws {
        let encodeur = JSONEncoder()
        encodeur.outputFormatting = [.sortedKeys]
        let donnees = try encodeur.encode(exemple)
        #expect(try JSONDecoder().decode(EtatSuivi.self, from: donnees) == exemple)
        let objet = try #require(try JSONSerialization.jsonObject(with: donnees) as? [String: Any])
        #expect(Set(objet.keys) == ["calculeLe", "cases", "cochees", "etape", "phase", "plan", "tache", "taches",
                                    "titreTache"])
    }

    /// Le `content-state` envoyé à l'essai témoin de la Tâche 1 (E2), recopié tel quel.
    @Test func theEssaiPayloadDecodes() throws {
        let json = """
        {
          "calculeLe" : 1796750116,
          "cases" : 11,
          "cochees" : 8,
          "etape" : "enCours",
          "phase" : 6,
          "plan" : "a",
          "tache" : 5,
          "taches" : 9,
          "titreTache" : "Tâche inventée cinq"
        }
        """
        #expect(try JSONDecoder().decode(EtatSuivi.self, from: Data(json.utf8)) == exemple)
    }

    private struct Champs {
        var jeton: String? = "0123456789abcdef"
        var feuille: String? = "feuille-0123456789abcdef"
        var mac: String? = "mac-fictif"
        var plan: String? = "2026-12-08-phase-6a-essai.md"
        var debut: Date? = Date(timeIntervalSince1970: 1_796_750_000)
        var environnement: String? = "development"
        var activite: String? = "activite-1"

        var demande: DemandeSuivi? {
            DemandeSuivi.valide(jeton: jeton, feuille: feuille, mac: mac, plan: plan, debut: debut,
                                environnement: environnement, activite: activite)
        }
    }

    private static func jeton(_ longueur: Int) -> String { String(repeating: "ab", count: longueur / 2) + (longueur % 2 == 1 ? "c" : "") }
    private static func feuille(_ longueur: Int) -> String { "feuille-" + String(repeating: "f", count: longueur - 8) }
    private static func texte(_ longueur: Int) -> String { String(repeating: "m", count: longueur) }
    private static func plan(_ longueur: Int) -> String { String(repeating: "p", count: longueur - 3) + ".md" }

    @Test func aDemandeIsRefusedWhenAFieldIsMalformed() throws {
        let valide = try #require(Champs().demande)
        #expect(valide == DemandeSuivi(jeton: "0123456789abcdef", feuille: "feuille-0123456789abcdef", mac: "mac-fictif",
                                       plan: "2026-12-08-phase-6a-essai.md",
                                       debut: Date(timeIntervalSince1970: 1_796_750_000), environnement: .development,
                                       activite: "activite-1"))
        #expect(Champs(environnement: "production").demande?.environnement == .production)

        let refusees: [(String, Champs)] = [
            ("jeton absent", Champs(jeton: nil)),
            ("jeton majuscule", Champs(jeton: "0123456789ABCDEF")),
            ("jeton non hexadécimal", Champs(jeton: "0123456789abcdeg")),
            ("jeton impair", Champs(jeton: Self.jeton(17))),
            ("jeton de 14", Champs(jeton: Self.jeton(14))),
            ("jeton de 402", Champs(jeton: Self.jeton(402))),
            ("jeton vide", Champs(jeton: "")),
            ("feuille absente", Champs(feuille: nil)),
            ("feuille sans préfixe", Champs(feuille: "autre-0123")),
            ("feuille de 201", Champs(feuille: Self.feuille(201))),
            ("mac absent", Champs(mac: nil)),
            ("mac vide", Champs(mac: "")),
            ("mac de 101", Champs(mac: Self.texte(101))),
            ("plan absent", Champs(plan: nil)),
            ("plan sans .md", Champs(plan: "plan.txt")),
            ("plan avec barre", Champs(plan: "dossier/plan.md")),
            ("plan de 201", Champs(plan: Self.plan(201))),
            ("environnement absent", Champs(environnement: nil)),
            ("environnement inconnu", Champs(environnement: "staging")),
            ("activité absente", Champs(activite: nil)),
            ("activité vide", Champs(activite: "")),
            ("activité de 101", Champs(activite: Self.texte(101))),
            ("début absent", Champs(debut: nil)),
        ]
        for (nom, champs) in refusees { #expect(champs.demande == nil, "\(nom) devrait être refusé") }

        let acceptees: [(String, Champs)] = [
            ("jeton de 16", Champs(jeton: Self.jeton(16))),
            ("jeton de 400", Champs(jeton: Self.jeton(400))),
            ("feuille de 200", Champs(feuille: Self.feuille(200))),
            ("mac de 100", Champs(mac: Self.texte(100))),
            ("plan de 200", Champs(plan: Self.plan(200))),
            ("activité de 100", Champs(activite: Self.texte(100))),
        ]
        for (nom, champs) in acceptees { #expect(champs.demande != nil, "\(nom) devrait être accepté") }
    }
}
