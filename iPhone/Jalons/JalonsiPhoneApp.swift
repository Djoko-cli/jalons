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
        Task { await Composition.modele.demarrer() }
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
        Journal.partage.ecrire("reveil", "cles=\(userInfo.count)")
        switch await lireSousDelai(.notification, secondes: Self.delaiReveil) {
        case .changee: return .newData
        case .inchangee: return .noData
        case .echec: return .failed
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
/// arrière-plan), et une minuterie d'une minute qui fait vieillir la liste sans lire. Le garde de lecture unique du
/// modèle absorbe un doublon avec la lecture du lancement.
struct Racine: View {
    let modele: ModeleZone
    @Environment(\.scenePhase) private var phase

    var body: some View {
        EcranProvisoire(modele: modele)
            .onChange(of: phase, initial: true) { _, nouvelle in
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

/// L'écran provisoire de la Tâche 6, remplacé à la Tâche 7 : les titres de la liste, la raison du vide et le pied.
struct EcranProvisoire: View {
    let modele: ModeleZone

    var body: some View {
        let liste = modele.liste
        List {
            if liste.deuxMac { Text("Deux Mac publient").font(.headline) }
            ForEach(liste.groupes, id: \.mac) { groupe in
                Section {
                    ForEach(groupe.lignes) { ligne in Text(ligne.titre) }
                } header: {
                    if liste.deuxMac { Text(groupe.mac) }
                }
            }
            if !liste.attentesSansFrise.isEmpty {
                Section {
                    ForEach(liste.attentesSansFrise) { attente in
                        VStack(alignment: .leading) {
                            Text(attente.titreFeuille)
                            Text(attente.enTete).font(.caption).foregroundStyle(.purple)
                        }
                    }
                }
            }
            if liste.sessionsIllisibles { Text("État des sessions illisible").foregroundStyle(.orange) }
            if let vide = liste.vide { Text(Self.texte(du: vide)).foregroundStyle(.secondary) }
        }
        .safeAreaInset(edge: .bottom) {
            if !liste.pied.texte.isEmpty {
                Text(liste.pied.texte)
                    .font(.footnote)
                    .foregroundStyle(liste.pied.avertit ? Color.orange : Color.secondary)
                    .padding()
            }
        }
    }

    /// Quatre raisons de n'avoir rien à montrer, chacune son texte.
    static func texte(du raison: RaisonVide) -> String {
        switch raison {
        case .premiereLecture: "Première lecture d'iCloud en cours"
        case .compteAbsent: "Aucun compte iCloud n'est connecté"
        case .injoignable: "Impossible de joindre iCloud, rien en cache"
        case .rienPublie: "Le Mac n'a encore rien publié"
        }
    }
}
