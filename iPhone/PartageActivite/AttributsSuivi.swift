import ActivityKit
import Foundation
import JalonsSnapshot

/// Les attributs de l'Activité « suivre un plan », fixes pour toute sa vie. L'état de contenu est celui que le Mac calcule
/// et envoie par push (`EtatSuivi`, décodé sans stratégie de clé ni de date). Le Mac et le début restent dans les attributs :
/// après un relancement, l'app y relit de quoi redéposer sa demande, sans rien garder dans le groupe d'apps.
struct AttributsSuivi: ActivityAttributes, Sendable {
    typealias ContentState = EtatSuivi

    var titreFeuille: String
    var feuille: String
    var plan: String
    var mac: String
    var debut: Date
}
