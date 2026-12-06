import JalonsLecture
import SwiftUI
import WidgetKit

/// Le widget « Jalons » : l'avancement de la feuille principale et les plans qui t'attendent. Son genre est celui de
/// l'essai de la phase 5 : un widget déjà posé le reste. Il ne rend jamais une frise vide : le cache partagé fait foi
/// quand la lecture d'iCloud échoue ou dépasse 10 s, et l'heure des données reste affichée.
struct EntreeJalons: TimelineEntry {
    let date: Date
    let resume: ResumeWidget
}

struct FournisseurJalons: TimelineProvider {
    private static let groupe = "group.io.github.djoko-cli.jalons"
    private static let journal = JournalFichier(dossier: JournalFichier.dossierDuGroupe(groupe), nom: "jalons-widgets.log")
    /// Au plus 6 h de frise : les points de bascule du résumé (une heure après la publication, minuit) y tiennent.
    private static let horizon: TimeInterval = 6 * 3_600

    private static var fichier: URL {
        (JournalFichier.dossierDuGroupe(groupe) ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("jalons-zone.json")
    }

    func placeholder(in context: Context) -> EntreeJalons { Self.entreeDuCache(Date()) }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (EntreeJalons) -> Void) {
        completion(Self.entreeDuCache(Date()))
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<EntreeJalons>) -> Void) {
        let famille = String(describing: context.family)
        Task {
            // Un fichier de moins de 2 min se rend tel quel ; sinon une lecture d'iCloud de 10 s au plus, puis le cache.
            // Le conteneur CloudKit n'est créé qu'ici, dans la vraie exécution.
            let resultat = await RafraichisseurPartage.rafraichir(
                source: CloudKitSourceZone(), fichier: Self.fichier, ageMinimal: 120, delai: 10,
                horloge: { Date() }, journal: { Self.journal.ecrire($0, $1) })
            let maintenant = Date()
            let entrees = Self.entrees(etat: resultat.etat, lien: resultat.lien, maintenant: maintenant)
            Self.journal.ecrire("timeline", "famille=\(famille) entrees=\(entrees.count) lien=\(Self.nom(resultat.lien))")
            completion(Timeline(entries: entrees, policy: .after(maintenant.addingTimeInterval(900))))
        }
    }

    /// Maintenant, et chaque date de bascule du résumé dans les 6 h ; chaque entrée recalcule le résumé à sa date, sur le
    /// même état.
    static func entrees(etat: EtatZone, lien: Lien, maintenant: Date) -> [EntreeJalons] {
        let premier = Lecture.resumeWidget(etat, lien: lien, maintenant: maintenant)
        var entrees = [EntreeJalons(date: maintenant, resume: premier)]
        for date in premier.changements where date > maintenant && date <= maintenant.addingTimeInterval(horizon) {
            entrees.append(EntreeJalons(date: date, resume: Lecture.resumeWidget(etat, lien: lien, maintenant: date)))
        }
        return entrees
    }

    /// Le cache partagé, sans iCloud : l'état et l'heure de sa dernière lecture, ou « jamais lu ».
    static func entreeDuCache(_ maintenant: Date) -> EntreeJalons {
        var etat = EtatZone()
        var lien = Lien.jamaisLu
        if case .success(let cache) = FichierCache.lire(fichier) {
            etat = cache.etat
            lien = cache.luLe.map { Lien.lu($0) } ?? .jamaisLu
        }
        return EntreeJalons(date: maintenant, resume: Lecture.resumeWidget(etat, lien: lien, maintenant: maintenant))
    }

    private static func nom(_ lien: Lien) -> String {
        switch lien {
        case .jamaisLu: "jamaisLu"
        case .lu: "lu"
        case .injoignable: "injoignable"
        case .compteAbsent: "compteAbsent"
        case .zoneAbsente: "zoneAbsente"
        }
    }
}

struct VueEntreeJalons: View {
    let entree: EntreeJalons
    @Environment(\.widgetFamily) private var famille
    @Environment(\.widgetRenderingMode) private var rendu

    var body: some View {
        VueWidget(resume: entree.resume, famille: familleDessinee, monochrome: rendu != .fullColor)
    }

    private var familleDessinee: FamilleWidget {
        switch famille {
        case .accessoryCircular: .rond
        case .accessoryRectangular: .rectangle
        case .systemMedium: .moyen
        default: .petit
        }
    }
}

struct WidgetJalons: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "io.github.djoko-cli.jalons.etat", provider: FournisseurJalons()) { VueEntreeJalons(entree: $0) }
            .configurationDisplayName("Jalons")
            .description("L'avancement de ta feuille principale et les plans qui t'attendent")
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .systemSmall, .systemMedium])
    }
}

@main
struct WidgetsJalons: WidgetBundle {
    var body: some Widget { WidgetJalons() }
}
