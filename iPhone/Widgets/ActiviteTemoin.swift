// Témoin de la Tâche 1 du plan 6a, remplacé à la Tâche 7.
import ActivityKit
import SwiftUI
import WidgetKit

/// L'Activité témoin (plan 6a, Tâche 1) : des textes seuls, pour constater l'arrivée des push sur l'écran verrouillé et
/// dans la Dynamic Island. L'heure est celle de `calculeLe`, lue comme des secondes depuis 1970 : une heure fausse de
/// 31 ans dirait un décodage de date.
struct ActiviteTemoin: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AttributsSuivi.self) { contexte in
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.ligne(contexte.state))
                Text(contexte.state.titreTache)
                Text(contexte.isStale ? "ANCIENNE · \(Self.heure(contexte.state))" : Self.heure(contexte.state))
            }
            .padding()
        } dynamicIsland: { contexte in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text(Self.ligne(contexte.state)) }
                DynamicIslandExpandedRegion(.trailing) { Text(Self.heure(contexte.state)) }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(contexte.isStale ? "ANCIENNE · \(contexte.state.titreTache)" : contexte.state.titreTache)
                }
            } compactLeading: {
                Text("\(contexte.state.tache)/\(contexte.state.taches)")
            } compactTrailing: {
                Text(contexte.isStale ? "ANCIENNE" : Self.heure(contexte.state))
            } minimal: {
                Text("\(contexte.state.tache)")
            }
        }
    }

    static func ligne(_ etat: AttributsSuivi.ContentState) -> String {
        "\(etat.etape) · phase \(etat.phase) · plan \(etat.plan ?? "–") · tâche \(etat.tache) sur \(etat.taches) · \(etat.cochees)/\(etat.cases)"
    }

    static func heure(_ etat: AttributsSuivi.ContentState) -> String {
        Date(timeIntervalSince1970: etat.calculeLe).formatted(.dateTime.hour().minute())
    }
}
