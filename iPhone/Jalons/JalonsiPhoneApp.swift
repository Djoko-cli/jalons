import JalonsLecture
import SwiftUI
import UIKit
import UserNotifications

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
        UNUserNotificationCenter.current().delegate = DelegueNotifications.partage
        TemoinAlerte.lancerSiDemande() // Témoin de la Tâche 1 du plan 6b, retiré à la Tâche 4.
        application.registerForRemoteNotifications()
        Task {
            let actives = Composition.reglageNotifications
            // Jamais en mode -fixture : la demande du système cacherait l'écran des captures.
            if actives, Composition.arguments.fixture == nil {
                if await CentreNotifications.autorisation() == .nonDecidee { _ = await CentreNotifications.demanderAutorisation() }
                let etat = await CentreNotifications.autorisation()
                Journal.partage.ecrire("notifications", "autorisation=\(DelegueNotifications.nom(etat))")
            }
            await Composition.modele.demarrer(notifications: actives)
            // Jamais en mode -fixture : l'Activité des captures est celle de la Tâche 7, sans dépôt.
            if Composition.arguments.fixture == nil { await Composition.activite.reconcilier() }
            else if let scenario = Composition.arguments.fixture, !Composition.arguments.galerie,
                    Fixtures.nomsActivite.contains(scenario) { FixtureActivite.demarrer(scenario: scenario) }
        }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        // Le jeton lui-même n'est jamais écrit : seule sa taille.
        Journal.partage.ecrire("push-enregistre", "octets=\(deviceToken.count)")
        if TemoinAlerte.demande { TemoinAlerte.ecrireJeton(deviceToken) } // Témoin du plan 6b, retiré à la Tâche 4.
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

/// Le délégué des notifications : une notification d'attente se montre aussi au premier plan, et la toucher ouvre la frise
/// de sa feuille.
final class DelegueNotifications: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let partage = DelegueNotifications()

    static func nom(_ autorisation: AutorisationNotifications) -> String {
        switch autorisation {
        case .accordee: "accordee"
        case .refusee: "refusee"
        case .nonDecidee: "nonDecidee"
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    /// UIKit attend la complétion d'un toucher sur le fil principal. La forme `async` de cette méthode, non isolée, la
    /// rendait depuis un fil de la concurrence : l'app touchée au premier plan s'arrêtait sur une assertion de UIKit
    /// (rapport de l'iPhone du 07/12/2026, SIGABRT sous `_updateSnapshotAndStateRestorationWithAction`). La complétion
    /// est donc rendue ici, de la tâche principale, et le journal dit sur quel fil.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let feuille = NotificationsAttente.lire(response.notification.request.content.userInfo)?.feuille
        let fin = FinDeToucher(rendre: completionHandler)
        Task { @MainActor in
            if let feuille { Composition.ouverture.demander(nom: feuille) }
            Journal.partage.ecrire("toucher", "fil=\(pthread_main_np() != 0 ? "principal" : "fond")")
            fin.rendre()
        }
    }
}

/// La complétion d'un toucher, portée jusqu'à la tâche principale. `@unchecked` : UIKit ne la déclare pas `Sendable`, mais
/// elle n'est appelée qu'une fois, et seulement sur le fil principal.
private struct FinDeToucher: @unchecked Sendable {
    let rendre: () -> Void
}

/// Ce qui suit le premier plan : une lecture à chaque passage à `.active` (le premier compris, car l'app a pu naître en
/// arrière-plan), et une minuterie d'une minute qui fait vieillir la liste sans lire. Deux lectures par lancement : celle
/// du lancement, puis celle du premier passage au premier plan, qui suit la première (le garde de lecture unique du
/// modèle les met l'une derrière l'autre, il n'en absorbe aucune).
struct Racine: View {
    let modele: ModeleZone
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if Composition.arguments.galerie {
                GalerieView(modele: modele, famille: Composition.arguments.famille)
            } else {
                ListeView(modele: modele, ouvrir: Composition.arguments.ouvrir, versLePied: Composition.arguments.versLePied,
                          ouvrirReglages: Composition.arguments.reglages)
            }
        }
            .onChange(of: phase, initial: true) { _, nouvelle in
                if nouvelle == .background { Journal.partage.ecrire("arriere-plan", "scene=background") }
                guard nouvelle == .active else { return }
                Journal.partage.ecrire("premier-plan", "ouvrir=\(Composition.arguments.ouvrir == nil ? "non" : "oui")")
                Task {
                    _ = await modele.rafraichir(.premierPlan)
                    if Composition.arguments.fixture == nil { await Composition.activite.reconcilier() }
                }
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
