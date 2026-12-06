import JalonsLecture
import SwiftUI
import WidgetKit

/// Témoin de la Tâche 1 du plan de la phase 5, remplacé à la Tâche 6 : chaque appel de la frise s'écrit au journal, avec
/// une lecture de la zone bornée à 10 s ; l'entrée montre le nombre d'attentes lu et l'heure de la lecture. Le genre est
/// celui du vrai widget : un widget posé pendant l'essai le reste ensuite.
struct EntreeTemoin: TimelineEntry {
    let date: Date
    let texte: String
}

struct FournisseurTemoin: TimelineProvider {
    private static let journal = JournalTemoin(nom: "jalons-widgets.log")

    func placeholder(in context: Context) -> EntreeTemoin { EntreeTemoin(date: .now, texte: "Jalons") }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (EntreeTemoin) -> Void) {
        completion(EntreeTemoin(date: .now, texte: "Jalons"))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<EntreeTemoin>) -> Void) {
        let famille = String(describing: context.family)
        Task {
            Self.journal.ecrire("timeline", "famille=\(famille)")
            let compteRendu = await JournalTemoin.lireLaZone(delai: 10)
            Self.journal.ecrire("lecture", "famille=\(famille) " + compteRendu)
            let attentes = compteRendu.split(separator: " ").first { $0.hasPrefix("attentes=") }.map { String($0.dropFirst(9)) } ?? "?"
            let heure = Date.now.formatted(date: .omitted, time: .shortened)
            let entree = EntreeTemoin(date: .now, texte: "\(attentes) attente(s) · \(heure)")
            completion(Timeline(entries: [entree], policy: .after(.now.addingTimeInterval(900))))
        }
    }
}

struct VueTemoin: View {
    let entree: EntreeTemoin

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Jalons (témoin)").font(.headline)
            Text(entree.texte).font(.caption)
        }
        .containerBackground(for: .widget) { Color.clear }
    }
}

struct WidgetEtatTemoin: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "io.github.djoko-cli.jalons.etat", provider: FournisseurTemoin()) { VueTemoin(entree: $0) }
            .configurationDisplayName("Jalons")
            .description("Témoin de la phase 5.")
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .systemSmall, .systemMedium])
    }
}

@main
struct WidgetsJalons: WidgetBundle {
    var body: some Widget { WidgetEtatTemoin() }
}
