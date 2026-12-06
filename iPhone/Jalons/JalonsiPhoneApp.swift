import JalonsLecture
import SwiftUI
import UIKit

@main
struct JalonsiPhoneApp: App {
    @UIApplicationDelegateAdaptor(DelegueApp.self) private var delegue

    var body: some Scene {
        WindowGroup { Racine(modele: Composition.modele) }
    }
}

/// Le délégué d'app : le lancement, l'enregistrement aux notifications silencieuses et leur réveil.
@MainActor
final class DelegueApp: NSObject, UIApplicationDelegate {
    /// Une lecture réveillée par une notification doit finir sous ce délai, sinon iOS ne la compte pas.
    static let delaiReveil: Double = 25

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        Journal.partage.ecrire("lancement", "mode=\(Composition.arguments.fixture == nil ? "normal" : "fixture")")
        application.registerForRemoteNotifications()
        Task {
            // Le réglage des notifications arrive à la Tâche 5 : d'ici là, toujours actives.
            await Composition.modele.demarrer(notifications: true)
            // Témoin de la Tâche 1 du plan de la phase 5, retiré à la Tâche 5 (jamais en mode -fixture : pas de CKContainer).
            if Composition.arguments.fixture == nil { await Temoin.demarrer() }
        }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        // Le jeton lui-même n'est jamais écrit : seule sa taille.
        Journal.partage.ecrire("push-enregistre", "octets=\(deviceToken.count)")
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        // Le code seul : le texte d'une erreur peut porter un nom d'appareil ou un chemin.
        Journal.partage.ecrire("push-echec", "code=\((error as NSError).code)")
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any]) async -> UIBackgroundFetchResult {
        // L'état de l'app au réveil sépare les réveils en arrière-plan des autres (instrument de l'essai témoin de la phase 5).
        Journal.partage.ecrire("reveil", "cles=\(userInfo.count) etat=\(Self.nomEtat(application.applicationState))")
        switch await lireSousDelai(.notification, secondes: Self.delaiReveil) {
        case .changee: return .newData
        case .inchangee: return .noData
        case .echec: return .failed
        }
    }

    static func nomEtat(_ etat: UIApplication.State) -> String {
        switch etat {
        case .active: "actif"
        case .inactive: "inactif"
        case .background: "arriere-plan"
        @unknown default: "inconnu"
        }
    }

    /// La lecture du modèle, ou `.echec` au bout du délai : la première des deux réponses l'emporte.
    private func lireSousDelai(_ raison: RaisonLecture, secondes: Double) async -> ResultatLecture {
        let (flux, suite) = AsyncStream.makeStream(of: ResultatLecture.self)
        let modele = Composition.modele
        Task { suite.yield(await modele.rafraichir(raison)) }
        let minuterie = Task {
            try? await Task.sleep(for: .seconds(secondes))
            suite.yield(.echec)
        }
        defer { minuterie.cancel() }
        for await resultat in flux { return resultat }
        return .echec
    }
}

/// Ce qui suit le premier plan : une lecture à chaque passage à `.active` (le premier compris, car l'app a pu naître en
/// arrière-plan), et une minuterie d'une minute qui fait vieillir la liste sans lire. Deux lectures par lancement : celle
/// du lancement, puis celle du premier passage au premier plan, qui suit la première (le garde de lecture unique du
/// modèle les met l'une derrière l'autre, il n'en absorbe aucune).
struct Racine: View {
    let modele: ModeleZone
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ListeView(modele: modele, ouvrir: Composition.arguments.ouvrir, versLePied: Composition.arguments.versLePied)
            .onChange(of: phase, initial: true) { _, nouvelle in
                if nouvelle == .background { Journal.partage.ecrire("arriere-plan", "scene=background") }
                guard nouvelle == .active else { return }
                Journal.partage.ecrire("premier-plan", "ouvrir=\(Composition.arguments.ouvrir == nil ? "non" : "oui")")
                Task { _ = await modele.rafraichir(.premierPlan) }
            }
            .task(id: phase == .active) {
                guard phase == .active else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(60))
                    if Task.isCancelled { break }
                    modele.recalculer()
                }
            }
    }
}
