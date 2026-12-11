import JalonsLecture
import JalonsSignes
import SwiftUI
import UIKit

/// Les Réglages : l'interrupteur des notifications d'attente, et ce qui l'empêche de marcher quand quelque chose ne va pas.
struct ReglagesView: View {
    let modele: ModeleZone
    @Environment(\.dismiss) private var fermer
    @Environment(\.scenePhase) private var phase
    @Environment(\.openURL) private var ouvrirURL
    @State private var actif = Composition.reglageNotifications
    @State private var suivre = Composition.reglageActivite
    @State private var autorisation = AutorisationNotifications.nonDecidee

    private var refusee: Bool { actif && autorisation == .refusee }
    private var enAttente: Bool { actif && modele.abonnementAlertesEnAttente }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Suivre un plan en direct", isOn: $suivre)
                } header: {
                    Text("Activité en direct")
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Le plan choisi s'affiche sur l'écran verrouillé et dans la Dynamic Island, 7 h 50 au plus. Il se choisit dans sa frise.")
                        if suivre && !Composition.activite.autorisees {
                            Text("Activités en direct refusées : autorisez-les dans les Réglages de l'iPhone")
                            Button("Ouvrir les Réglages") {
                                if let url = URL(string: UIApplication.openSettingsURLString) { ouvrirURL(url) }
                            }
                        }
                        if let suivi = Composition.activite.enCours {
                            Text("Suivi en cours : \(suivi.libelle)")
                            Button("Arrêter le suivi") { Task { await Composition.activite.arreter() } }
                        }
                    }
                }
                Section {
                    Toggle("Me prévenir quand un plan m'attend", isOn: $actif)
                } footer: {
                    if refusee || enAttente {
                        VStack(alignment: .leading, spacing: 8) {
                            if refusee {
                                Text("Notifications refusées : autorisez-les dans les Réglages de l'iPhone")
                                Button("Ouvrir les Réglages") {
                                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { ouvrirURL(url) }
                                }
                            }
                            if enAttente { Text("Abonnement en attente d'iCloud") }
                        }
                    }
                }
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("OK") { fermer() } }
            }
        }
        .task(id: phase) {
            // Au retour des Réglages de l'iPhone, l'état de l'autorisation se relit.
            if phase == .active { autorisation = await CentreNotifications.autorisation() }
        }
        .onChange(of: suivre) { _, nouveau in
            Composition.reglageActivite = nouveau
            Task { await Composition.activite.regler(nouveau) }
        }
        .onChange(of: actif) { _, nouveau in
            Composition.reglageNotifications = nouveau
            Task {
                // Jamais en mode -fixture : la demande du système cacherait l'écran des captures.
                if nouveau, Composition.arguments.fixture == nil, await CentreNotifications.autorisation() == .nonDecidee {
                    _ = await CentreNotifications.demanderAutorisation()
                }
                autorisation = await CentreNotifications.autorisation()
                Journal.partage.ecrire("notifications", "reglage=\(nouveau ? "actif" : "coupe") autorisation=\(DelegueNotifications.nom(autorisation))")
                await modele.reglerNotifications(nouveau)
            }
        }
    }
}
