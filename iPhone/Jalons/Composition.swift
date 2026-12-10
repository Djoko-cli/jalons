import Foundation
import JalonsLecture
import WidgetKit

/// Les arguments de lancement : `-fixture <nom>` (source inventée, aucun iCloud) et `-ouvrir <nom d'enregistrement>`
/// (la feuille que l'écran ouvre au lancement, pour les captures de la frise) ; `-pied` fait défiler la frise
/// ouverte jusqu'à son pied. Seulement avec `-fixture`, pour les captures : `-reglages` ouvre la feuille des Réglages,
/// `-lien <url>` passe par la même fonction qu'un lien `jalons://feuille/<nom>` touché, et `-galerie` montre les quatre
/// familles de widgets sur l'état du scénario, à la place de la liste ; `-famille rond|rectangle|petit|moyen` n'en rend qu'une.
struct ArgumentsLancement: Equatable {
    var fixture: String?
    var ouvrir: String?
    var versLePied: Bool
    var reglages: Bool
    var galerie: Bool
    var famille: String?
    var lien: URL?

    init(_ arguments: [String]) {
        func valeur(apres drapeau: String) -> String? {
            guard let i = arguments.firstIndex(of: drapeau), i + 1 < arguments.count else { return nil }
            return arguments[i + 1]
        }
        fixture = valeur(apres: "-fixture")
        ouvrir = valeur(apres: "-ouvrir")
        versLePied = arguments.contains("-pied")
        reglages = fixture != nil && arguments.contains("-reglages")
        galerie = fixture != nil && arguments.contains("-galerie")
        famille = galerie ? valeur(apres: "-famille") : nil
        lien = fixture == nil ? nil : valeur(apres: "-lien").flatMap { URL(string: $0) }
    }
}

/// L'assemblage de l'app : la source, le cache et le journal du modèle. Seule la marche normale crée un `CKContainer`
/// (`CloudKitSourceZone`) : l'app des captures n'est pas signée, et un `CKContainer` sans droits iCloud fait planter le processus.
@MainActor
enum Composition {
    static let arguments = ArgumentsLancement(ProcessInfo.processInfo.arguments)
    static let modele: ModeleZone = {
        let modele = creer(arguments)
        brancher(modele)
        return modele
    }()
    /// Les ouvertures de frise demandées par un lien ou une notification.
    static let ouverture = DemandesOuverture()
    /// La zone CloudKit : seulement en marche normale, jamais en mode `-fixture` (un `CKContainer` sans droits fait planter).
    private static let cloud: CloudKitSourceZone? = arguments.fixture == nil ? CloudKitSourceZone() : nil
    /// L'Activité en direct : sans dépôt en mode `-fixture`.
    static let activite = ModeleActivite(modele: modele, depot: cloud, environnement: ModeleActivite.environnementDuBuild,
                                         reglage: { reglageActivite })

    /// Un lien `jalons://feuille/<nom>` : la même fonction pour un lien touché et pour `-lien` (captures). Un lien de
    /// l'Activité (`?source=activite`) date le regard de Djoko : il s'écrit au journal, ceux des widgets non.
    static func ouvrirLien(_ url: URL) {
        guard let nom = Liens.feuille(url) else { return }
        if Liens.source(url) == "activite" { Journal.partage.ecrire("lien", "source=activite") }
        ouverture.demander(nom: nom)
    }

    private static let cleActivite = "activiteEnDirect"
    /// Le réglage « Suivre un plan en direct » (V1) : dans le conteneur du groupe, clé absente = coupé. En mode `-fixture`,
    /// actif d'office (captures).
    static var reglageActivite: Bool {
        get { arguments.fixture != nil ? true : ReconciliationSuivi.reglageActif(reglages.object(forKey: cleActivite)) }
        set { reglages.set(newValue, forKey: cleActivite) }
    }

    private static let cleReglage = "notificationsAttente"
    /// Le réglage « Me prévenir quand un plan m'attend » (I5 du plan) : dans le conteneur du groupe, clé absente = vraie ;
    /// actif tant que Djoko ne l'a pas coupé.
    private static var reglages: UserDefaults { UserDefaults(suiteName: Journal.groupe) ?? .standard }
    static var reglageNotifications: Bool {
        get { reglages.object(forKey: cleReglage) as? Bool ?? true }
        set { reglages.set(newValue, forKey: cleReglage) }
    }

    /// Après chaque lecture : les widgets se rechargent quand l'état a changé, et les notifications dont l'attente est
    /// résolue et les alertes de trop (toutes sauf la plus récente) se retirent (jamais après une lecture en échec : `aRetirer` rend alors rien). Jamais en mode `-fixture`.
    private static func brancher(_ modele: ModeleZone) {
        guard arguments.fixture == nil else { return }
        modele.apresLecture = { etat, lien, resultat in
            if resultat == .changee {
                WidgetCenter.shared.reloadAllTimelines()
                Journal.partage.ecrire("widgets", "widgets=recharges")
            }
            guard case .lu = lien else { return }
            let livrees = await CentreNotifications.livrees()
            let retraits = NotificationsAttente.aRetirer(livrees, etat: etat, lien: lien, maintenant: Date())
            CentreNotifications.retirer(retraits)
            Journal.partage.ecrire("retrait", "nombre=\(retraits.count)")
        }
    }

    static func creer(_ arguments: ArgumentsLancement) -> ModeleZone {
        let journal: @Sendable (String, String) -> Void = { Journal.partage.ecrire($0, $1) }
        guard let nom = arguments.fixture else {
            return ModeleZone(source: cloud ?? CloudKitSourceZone(), fichierCache: cacheDeLApp(), journal: journal)
        }
        guard let scenario = Fixtures.scenario(nom, maintenant: Date()) else { fatalError("fixture inconnue") }
        // Un cache neuf, au nom propre au lancement : un scénario ne lit jamais l'état d'un autre.
        let fichier = FileManager.default.temporaryDirectory
            .appendingPathComponent("jalons-fixture-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("cache.json")
        if let cache = scenario.cache { try? FichierCache.ecrire(cache, vers: fichier) }
        return ModeleZone(source: scenario.source, fichierCache: fichier, journal: journal)
    }

    /// Le cache vit dans le conteneur du groupe d'apps (`Library/jalons-zone.json`), ou dans celui de l'app sans groupe.
    private static func cacheDeLApp() -> URL? {
        let gestionnaire = FileManager.default
        if let groupe = gestionnaire.containerURL(forSecurityApplicationGroupIdentifier: Journal.groupe) {
            return groupe.appendingPathComponent("Library", isDirectory: true).appendingPathComponent("jalons-zone.json")
        }
        return gestionnaire.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("jalons-zone.json")
    }
}
