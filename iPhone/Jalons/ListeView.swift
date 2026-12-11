import JalonsLecture
import JalonsSignes
import JalonsSnapshot
import SwiftUI

/// La liste des feuilles publiées par le Mac. Une ligne ouvrable pousse sa frise, par son nom d'enregistrement.
struct ListeView: View {
    let modele: ModeleZone
    /// Le nom d'enregistrement de la feuille à ouvrir au lancement (captures), une fois que la liste la porte.
    var ouvrir: String?
    var versLePied = false
    /// Ouvre la feuille des Réglages au lancement (captures).
    var ouvrirReglages = false
    @State private var chemin: [String] = []
    @State private var dejaOuvert = false
    @State private var reglagesOuverts = false

    var body: some View {
        let liste = modele.liste
        NavigationStack(path: $chemin) {
            Group {
                if let vide = liste.vide {
                    EtatVideView(raison: vide)
                } else {
                    contenu(liste)
                }
            }
            .navigationTitle("Jalons")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { reglagesOuverts = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Réglages")
                }
            }
            .navigationDestination(for: String.self) { nom in
                FriseView(modele: modele, nom: nom, versLePied: versLePied)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !liste.deuxMac { PiedView(pied: liste.pied).frame(maxWidth: .infinity).background(.bar) }
            }
        }
        .onChange(of: liste, initial: true) { _, nouvelle in
            ouvrirSiBesoin(nouvelle)
            traiterDemande(nouvelle)
        }
        .onChange(of: Composition.ouverture.demande, initial: true) { _, _ in traiterDemande(modele.liste) }
        .onOpenURL { url in Composition.ouvrirLien(url) }
        .sheet(isPresented: $reglagesOuverts) { ReglagesView(modele: modele) }
        .task {
            if ouvrirReglages { reglagesOuverts = true }
            if let lien = Composition.arguments.lien { Composition.ouvrirLien(lien) }
        }
    }

    /// Une demande de frise (lien, notification) : la frise s'ouvre si la liste porte une ligne ouvrable de ce nom, sinon
    /// rien ne change. Tant que la liste attend sa première lecture, la demande reste en attente.
    private func traiterDemande(_ liste: Liste) {
        guard let demande = Composition.ouverture.demande else { return }
        if liste.vide == .premiereLecture { return }
        Composition.ouverture.demande = nil
        let ouvrable = liste.groupes.contains { $0.lignes.contains { $0.id == demande.nom && $0.ouvrable } }
        if ouvrable { chemin = [demande.nom] }
        Journal.partage.ecrire("lien", "ouvert=\(ouvrable ? "oui" : "non")")
    }

    private func contenu(_ liste: Liste) -> some View {
        List {
            if liste.deuxMac || liste.sessionsIllisibles {
                Section {
                    if liste.deuxMac { Avertissement(texte: "Deux Mac publient") }
                    if liste.sessionsIllisibles { Avertissement(texte: "État des sessions illisible") }
                }
            }
            ForEach(liste.groupes, id: \.mac) { groupe in
                Section {
                    ForEach(groupe.lignes) { ligne in LigneView(ligne: ligne) }
                } header: {
                    if liste.deuxMac { Text(groupe.mac) }
                } footer: {
                    if liste.deuxMac { PiedView(pied: groupe.pied, marge: 0) }
                }
            }
            if !liste.attentesSansFrise.isEmpty {
                Section {
                    ForEach(liste.attentesSansFrise) { attente in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(attente.titreFeuille).font(.body)
                            AttenteView(enTete: attente.enTete, detail: attente.question, type: .question)
                        }
                        .padding(.vertical, 2)
                    }
                } header: {
                    Text("Attentes sans frise").foregroundStyle(Teinte.attente.couleur)
                }
            }
        }
    }

    private func ouvrirSiBesoin(_ liste: Liste) {
        guard let ouvrir, !dejaOuvert,
              liste.groupes.contains(where: { $0.lignes.contains { $0.id == ouvrir && $0.ouvrable } }) else { return }
        dejaOuvert = true
        chemin = [ouvrir]
    }
}

/// Une ligne d'avertissement, en orange (le canal des avertissements seulement).
private struct Avertissement: View {
    let texte: String

    var body: some View {
        Label(texte, systemImage: Signes.avertissement.glyphe)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Teinte.avertissement.couleur)
            .accessibilityLabel("\(Signes.avertissement.libelle) : \(texte)")
    }
}

/// Une ligne de feuille : l'anneau d'avancement (ou le triangle d'avertissement), le titre, le résumé du Mac et la
/// pastille violette quand la feuille ou un de ses plans attend.
private struct LigneView: View {
    let ligne: LigneFeuille

    var body: some View {
        if ligne.ouvrable {
            NavigationLink(value: ligne.id) { rangee }
        } else {
            rangee
        }
    }

    private var rangee: some View {
        HStack(spacing: 12) {
            icone.frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(ligne.titre).font(.body)
                Text(resume).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if attend {
                Circle().fill(Teinte.attente.couleur).frame(width: 10, height: 10)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([ligne.titre, resume, attend ? "un plan vous attend" : nil].compactMap { $0 }.joined(separator: ", "))
    }

    @ViewBuilder private var icone: some View {
        switch ligne.contenu {
        case .lisible(_, let avancement, let finie, _):
            AnneauDAvancement(avancement: avancement, finie: finie).padding(3)
        case .echec, .formatPlusRecent, .illisible:
            Image(systemName: Signes.avertissement.glyphe)
                .font(.title3)
                .foregroundStyle(Teinte.avertissement.couleur)
                .accessibilityLabel(Signes.avertissement.libelle)
        }
    }

    private var resume: String {
        switch ligne.contenu {
        case .lisible(let resume, _, _, _): resume
        case .echec(let texte, _): texte
        case .formatPlusRecent: "Format plus récent : mettez à jour l'app depuis Xcode"
        case .illisible: "Instantané illisible"
        }
    }

    private var attend: Bool {
        switch ligne.contenu {
        case .lisible(_, _, _, let attend), .echec(_, let attend): attend
        case .formatPlusRecent, .illisible: false
        }
    }
}
