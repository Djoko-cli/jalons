import ActivityKit
import Foundation

/// L'Activité des captures et du banc d'hôte (`-fixture activite-…`, hors `-galerie`) : démarrée localement, `pushType: nil`,
/// sans CloudKit, sans dépôt ni jeton. Seulement en mode `-fixture` ; le journal ne porte ni titre ni plan, seulement le nom
/// du scénario et un résultat.
@MainActor
enum FixtureActivite {
    static func demarrer(scenario: String) {
        guard let inventee = Fixtures.activite(scenario, maintenant: Date()) else { return }
        let peremption = inventee.ancienne ? Date().addingTimeInterval(-1) : Date().addingTimeInterval(3_600)
        let contenu = ActivityContent(state: inventee.etat, staleDate: peremption)
        do {
            _ = try Activity.request(attributes: inventee.attributs, content: contenu, pushType: nil)
            Journal.partage.ecrire("activite", "fixture=\(scenario) demarree=oui")
        } catch {
            Journal.partage.ecrire("activite", "fixture=\(scenario) demarree=non code=\((error as NSError).code)")
        }
    }
}
