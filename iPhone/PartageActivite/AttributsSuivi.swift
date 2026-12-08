// Témoin de la Tâche 1 du plan 6a, remplacé à la Tâche 6.
import ActivityKit
import Foundation

/// Les attributs de l'Activité « suivre un plan », fixes pour toute sa vie. L'état provisoire porte exactement les clés
/// JSON d'`EtatSuivi` (Tâche 2) : un état poussé par le Mac s'y décode sans stratégie de clé ni de date, l'heure du
/// calcul étant un `Double` de secondes depuis 1970.
struct AttributsSuivi: ActivityAttributes, Sendable {
    struct ContentState: Codable, Hashable, Sendable {
        var etape: String
        var phase: Int
        var plan: String?
        var tache: Int
        var taches: Int
        var titreTache: String
        var cochees: Int
        var cases: Int
        var calculeLe: Double
    }

    var titreFeuille: String
    var feuille: String
    var plan: String
}
