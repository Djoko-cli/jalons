import ActivityKit
import SwiftUI
import WidgetKit

/// L'Activité en direct « Jalons » : écran verrouillé et Dynamic Island (V3 à V5). Toucher l'Activité ouvre la frise de sa
/// feuille. Aucune vue n'emploie `.fixedSize()` sur un texte vivant (observation 0366).
struct ActiviteJalons: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AttributsSuivi.self) { contexte in
            VueSuiviEcran(attributs: contexte.attributes, etat: contexte.state, ancienne: contexte.isStale)
                .widgetURL(Self.lien(contexte.attributes))
        } dynamicIsland: { contexte in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Self.region(.gauche, contexte) }
                DynamicIslandExpandedRegion(.center) { Self.region(.centre, contexte) }
                DynamicIslandExpandedRegion(.trailing) { Self.region(.droite, contexte) }
                DynamicIslandExpandedRegion(.bottom) { Self.region(.bas, contexte) }
            } compactLeading: {
                VueSuiviCompacteGauche(etat: contexte.state)
            } compactTrailing: {
                VueSuiviCompacteDroite(etat: contexte.state, ancienne: contexte.isStale)
            } minimal: {
                VueSuiviMinimale(etat: contexte.state, ancienne: contexte.isStale)
            }
            .widgetURL(Self.lien(contexte.attributes))
        }
    }

    static func lien(_ attributs: AttributsSuivi) -> URL? {
        URL(string: "jalons://feuille/\(attributs.feuille)?source=activite")
    }

    private static func region(_ region: RegionSuivi, _ contexte: ActivityViewContext<AttributsSuivi>) -> some View {
        VueSuiviDepliee(attributs: contexte.attributes, etat: contexte.state, ancienne: contexte.isStale, region: region)
    }
}
