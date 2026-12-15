import JalonsCore
import JalonsLecture
import JalonsSignes
import JalonsSnapshot
import SwiftUI
import UIKit

/// La frise d'une feuille, sur le modèle de celle du Mac : l'en-tête, les phases sur leur rail, les plans, les tâches et
/// leurs étapes ; les avis, les avertissements et le pied restent épinglés en bas, comme celui de la liste. La phase en
/// cours, celles qui portent une attente et les étapes de la prochaine tâche sont dépliées d'office ; le reste se
/// déplie à la main.
struct FriseView: View {
    let modele: ModeleZone
    let nom: String
    var versLePied = false
    /// Les phases et les tâches dépliées ou repliées à la main ; sinon ce que dit la frise.
    @State private var phases: [Int: Bool] = [:]
    @State private var taches: [String: Bool] = [:]
    /// Les passages dépliés ou repliés à la main, par phase et par clé de passages (la tâche et le rang de l'étape).
    @State private var passages: [String: Bool] = [:]
    @State private var suivreActif = Composition.reglageActivite
    @State private var echecSuivi: EchecSuivi?
    @Environment(\.openURL) private var ouvrirURL

    var body: some View {
        if let frise = modele.frise(nom: nom) {
            ScrollViewReader { lecteur in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        EnTete(frise: frise)
                            .padding(.horizontal, 16)
                            .padding(.bottom, 12)
                        if !frise.phases.isEmpty { Divider().opacity(0.5) }
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(frise.phases.enumerated()), id: \.element.id) { index, phase in
                                PhaseView(
                                    phase: phase, estPremiere: index == 0, estDerniere: index == frise.phases.count - 1,
                                    precedenteFaite: index > 0 && frise.phases[index - 1].etat == .done,
                                    depliee: Binding(get: { phases[phase.id] ?? phase.depliee }, set: { phases[phase.id] = $0 }),
                                    tache: { cle, defaut in
                                        Binding(get: { taches["\(phase.id)-\(cle)"] ?? defaut }, set: { taches["\(phase.id)-\(cle)"] = $0 })
                                    },
                                    passage: { cle, defaut in
                                        Binding(get: { passages["\(phase.id)-\(cle)"] ?? defaut },
                                                set: { passages["\(phase.id)-\(cle)"] = $0 })
                                    })
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .id("fin")
                    }
                }
                .background(Color(.systemGroupedBackground))
                .alert(
                    EchecSuivi.titre,
                    isPresented: Binding(get: { echecSuivi != nil }, set: { if !$0 { echecSuivi = nil } }),
                    presenting: echecSuivi
                ) { _ in
                    Button("OK", role: .cancel) {}
                } message: { echec in
                    Text(echec.raison)
                }
                .task {
                    // Le défilement attend que la frise soit mise en page.
                    guard versLePied else { return }
                    try? await Task.sleep(for: .milliseconds(400))
                    lecteur.scrollTo("fin", anchor: .bottom)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(spacing: 0) {
                        Divider().opacity(0.5)
                        PiedDeFrise(frise: frise)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .background(.bar)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { suivreActif = Composition.reglageActivite }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if suivreActif { menuSuivi(frise) }
                }
            }
        } else {
            Text("Cette feuille n'est plus publiée par le Mac")
                .foregroundStyle(Color.secondary)
                .multilineTextAlignment(.center)
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Le suivi en direct (V2)

extension FriseView {
    /// Un élément par plan non fini, dans l'ordre des phases ; « Arrêter le suivi » quand un suivi court sur cette feuille.
    /// Activités refusées : un seul élément, qui ouvre les Réglages.
    @ViewBuilder
    fileprivate func menuSuivi(_ frise: Frise) -> some View {
        let activite = Composition.activite
        Menu {
            if !activite.autorisees {
                Button("Activités en direct refusées") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { ouvrirURL(url) }
                }
            } else {
                ForEach(frise.plansSuivables) { plan in
                    Button(plan.libelle) {
                        Task { echecSuivi = await activite.suivre(nom: nom, titreFeuille: frise.titre, plan: plan.nom) }
                    }
                }
                if frise.plansSuivables.isEmpty { Button("Aucun plan à suivre") {}.disabled(true) }
                if activite.enCours?.feuille == nom {
                    Button("Arrêter le suivi", role: .destructive) { Task { await activite.arreter() } }
                }
            }
        } label: {
            Image(systemName: "dot.radiowaves.left.and.right")
        }
        .accessibilityLabel("Suivre en direct")
    }
}

// MARK: - L'en-tête

private struct EnTete: View {
    let frise: Frise

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(frise.titre)
                .font(.title3.weight(.semibold))
                .lineLimit(3)
            if let echec = frise.echec {
                // Une feuille en échec montre son texte, jamais une barre à 0 %.
                Label(echec, systemImage: Signes.avertissement.glyphe)
                    .font(.callout)
                    .foregroundStyle(Teinte.avertissement.couleur)
            } else {
                HStack(spacing: 8) {
                    BarreDAvancement(avancement: frise.avancement, finie: frise.finie)
                    Text(Wording.percent(frise.avancement))
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(Color.secondary)
                }
                if !frise.resume.isEmpty {
                    Text(frise.resume).font(.subheadline).foregroundStyle(Color.secondary)
                }
                if let ligne = frise.lignePhases {
                    Text(ligne).font(.caption).foregroundStyle(Color.secondary)
                }
            }
            ForEach(frise.attentes) { attente in
                AttenteView(enTete: attente.enTete, detail: attente.detail, type: attente.type, session: attente.session)
                    .padding(.top, 2)
            }
            if let renvoi = frise.renvoi {
                LigneRenvoi(renvoi: renvoi)
            }
        }
    }
}

/// Le renvoi vers la frise du dépôt qui porte les attentes : un lien quand la frise s'ouvre, du texte seul sinon (m21).
private struct LigneRenvoi: View {
    let renvoi: Renvoi

    var body: some View {
        if renvoi.ouvrable {
            NavigationLink(value: renvoi.nomCible) { contenu(avecChevron: true).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .padding(.top, 2)
                .accessibilityLabel(renvoi.texte)
                .accessibilityHint("Ouvre la frise qui porte ces attentes")
        } else {
            contenu(avecChevron: false)
                .padding(.top, 2)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(renvoi.texte)
        }
    }

    private func contenu(avecChevron: Bool) -> some View {
        HStack(spacing: 6) {
            Label(renvoi.texte, systemImage: Signes.attente([renvoi.type])?.glyphe ?? "hand.raised.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Teinte.attente.couleur)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if avecChevron { Image(systemName: "chevron.right").font(.caption2.weight(.semibold)).foregroundStyle(.tertiary) }
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 8)
        .background(Teinte.attente.couleur.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

// MARK: - Une phase

private struct PhaseView: View {
    let phase: PhaseAffichee
    let estPremiere: Bool
    let estDerniere: Bool
    let precedenteFaite: Bool
    let depliee: Binding<Bool>
    let tache: (String, Bool) -> Binding<Bool>
    let passage: (String, Bool) -> Binding<Bool>

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            RailDePhase(phase: phase, estPremiere: estPremiere, estDerniere: estDerniere, precedenteFaite: precedenteFaite)
            Group {
                if peutSeDeplier {
                    DisclosureGroup(isExpanded: depliee) {
                        PlansView(phase: phase, tache: tache, passage: passage).padding(.top, 4)
                    } label: {
                        entete
                    }
                } else {
                    entete
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background {
                // Le fond groupé d'iOS, comme la liste ; la marque d'accent de la phase en cours se pose par-dessus.
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(.secondarySystemGroupedBackground))
                    if phase.etat == .current {
                        RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Teinte.enCours.couleur.opacity(0.14))
                    }
                }
            }
            .padding(.bottom, estDerniere ? 0 : 6)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var peutSeDeplier: Bool {
        phase.plans.contains { !$0.taches.isEmpty || !$0.attentes.isEmpty } || !phase.plansIllisibles.isEmpty
    }

    private var entete: some View {
        HStack(alignment: .center, spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text("PHASE \(phase.id)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.secondary)
                    // Comme sur le Mac : rien sur la ligne d'une phase cochée (le modèle y met 0).
                    if phase.resteAvecVous > 0 { CompteAvecVous(phase.resteAvecVous) }
                }
                Text(phase.titre)
                    .font(phase.etat == .current ? .body.weight(.semibold) : .body)
                    .foregroundStyle(phase.etat == .upcoming ? Color.secondary : Color.primary)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 8)
            if let signe = Signes.attente(phase.typesAttente) {
                Image(systemName: signe.glyphe)
                    .font(.caption)
                    .foregroundStyle(signe.teinte.couleur)
                    .accessibilityLabel(phase.sessionsQuiAttendent ?? signe.libelle)
            }
            Text(phase.sousTitre)
                .font(.caption.monospacedDigit())
                .foregroundStyle(phase.sousTitreAvertit ? Teinte.avertissement.couleur : Color.secondary)
        }
    }
}

/// Le rail : un segment vers la phase précédente, le nœud, un segment vers la suivante (vert entre phases finies).
private struct RailDePhase: View {
    let phase: PhaseAffichee
    let estPremiere: Bool
    let estDerniere: Bool
    let precedenteFaite: Bool

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(estPremiere ? Color.clear : Rail.couleur(fait: precedenteFaite))
                .frame(width: 2, height: 12)
            NoeudDePhase(phase.etat, avancement: phase.avancement)
                .frame(width: 22, height: 22)
                .accessibilityLabel(phase.etat == .done ? "terminée" : phase.etat == .current ? "en cours" : "à venir")
            Rectangle()
                .fill(estDerniere ? Color.clear : Rail.couleur(fait: phase.etat == .done))
                .frame(width: 2)
                .frame(maxHeight: .infinity)
        }
        .frame(width: 22)
    }
}

// MARK: - Plans, tâches, étapes

private struct PlansView: View {
    let phase: PhaseAffichee
    let tache: (String, Bool) -> Binding<Bool>
    let passage: (String, Bool) -> Binding<Bool>

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(phase.plans.enumerated()), id: \.offset) { _, plan in
                if plan.montreTitre { EnTetePlan(plan: plan) }
                ForEach(plan.attentes) { attente in
                    AttenteView(enTete: attente.enTete, detail: attente.detail, type: attente.type, session: attente.session)
                }
                ForEach(Array(plan.taches.enumerated()), id: \.offset) { _, item in
                    TacheView(tache: item, depliee: tache(item.cle, item.depliee), passage: passage)
                }
            }
            ForEach(phase.plansIllisibles, id: \.self) { texte in
                Label(texte, systemImage: Signes.avertissement.glyphe)
                    .font(.caption)
                    .foregroundStyle(Teinte.avertissement.couleur)
            }
        }
    }
}

/// Le titre d'un plan, avec le glyphe de branche et le nom de la copie quand il a été lu dans une autre copie de travail.
private struct EnTetePlan: View {
    let plan: PlanAffiche

    var body: some View {
        HStack(spacing: 4) {
            if plan.copie != nil {
                Image(systemName: Signes.copie.glyphe)
            }
            Text(plan.titre).lineLimit(1).multilineTextAlignment(.leading)
            if let copie = plan.copie {
                Text("· \(copie)").lineLimit(1).truncationMode(.middle)
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Color.secondary)
        .padding(.top, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(plan.aideCopie.map { "\(plan.titre), \($0)" } ?? plan.titre)
    }
}

private struct TacheView: View {
    let tache: TacheAffichee
    let depliee: Binding<Bool>
    let passage: (String, Bool) -> Binding<Bool>

    var body: some View {
        if tache.etapes.isEmpty {
            ligne
        } else {
            DisclosureGroup(isExpanded: depliee) {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(tache.etapes.enumerated()), id: \.offset) { _, etape in
                        EtapeView(etape: etape, tacheSuivante: tache.estSuivante,
                                  deplie: etape.passages.isEmpty ? nil : passage(etape.clePassages, etape.passagesDeplies))
                    }
                }
                .padding(.top, 3)
            } label: {
                ligne
            }
        }
    }

    private var ligne: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            IconeDeTache(tache.etat, part: tache.part)
            VStack(alignment: .leading, spacing: 1) {
                Text(tache.libelle)
                    .font(.callout)
                    .foregroundStyle(tache.etat == .done || tache.etat == .deferred ? Color.secondary : Color.primary)
                    .multilineTextAlignment(.leading)
                if tache.resteAvecVous > 0 { CompteAvecVous(tache.resteAvecVous) }
            }
            Spacer(minLength: 6)
            if let compte = tache.compte {
                Text(compte).font(.caption.monospacedDigit()).foregroundStyle(Color.secondary)
            }
        }
    }
}

/// Une étape, comme sur le Mac : son glyphe et son libellé (la suivante n'est mise en avant que dans la prochaine tâche),
/// la silhouette rose d'une étape avec vous en fin de ligne, puis, pour une étape à passages, le « k/n » et le chevron
/// qui montre ou cache ses passages, en retrait derrière un filet (rose pour une étape avec vous).
private struct EtapeView: View {
    let etape: EtapeAffichee
    let tacheSuivante: Bool
    /// Le dépli de ses passages (un toucher l'emporte sur `passagesDeplies`) ; nil sans passage.
    let deplie: Binding<Bool>?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ligne
            if let deplie, deplie.wrappedValue {
                passages
            }
        }
    }

    private var ligne: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            IconeDEtape(etape.etat)
            libelle(etape)
            Spacer(minLength: 0)
            if etape.avecVous { MarqueAvecVous() }
            if let deplie {
                if let compte = etape.comptePassages {
                    Text(compte)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(etape.avecVous ? Signes.avecToi.teinte.couleur : Color.secondary)
                        .accessibilityLabel(etape.comptePassagesDit ?? compte)
                }
                Button {
                    deplie.wrappedValue.toggle()
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(deplie.wrappedValue ? 90 : 0))
                        .frame(minWidth: 32, minHeight: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Passages de \(etape.libelle)")
                .accessibilityValue(deplie.wrappedValue ? "dépliés" : "repliés")
            }
        }
    }

    private var passages: some View {
        HStack(alignment: .top, spacing: 8) {
            Rectangle()
                .fill(etape.avecVous ? Signes.avecToi.teinte.couleur : Color.secondary.opacity(0.35))
                .frame(width: 2)
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Array(etape.passages.enumerated()), id: \.offset) { _, passage in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        IconeDEtape(passage.etat)
                        libelle(passage)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 6)
    }

    private func libelle(_ etape: EtapeAffichee) -> some View {
        let suivante = etape.etat == .next && tacheSuivante
        return Text(etape.libelle)
            .font(suivante ? .caption.weight(.semibold) : .caption)
            .foregroundStyle(suivante ? Color.primary : Color.secondary)
            .multilineTextAlignment(.leading)
    }
}

// MARK: - Le pied

private struct PiedDeFrise: View {
    let frise: Frise

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !frise.avis.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(frise.avis, id: \.self) { avis in
                        Label(avis, systemImage: Signes.avertissement.glyphe).font(.caption2)
                    }
                }
                .foregroundStyle(Teinte.avertissement.couleur)
            }
            if let titre = frise.avertissements.first {
                // L'orange ne vaut que pour les avertissements.
                VStack(alignment: .leading, spacing: 2) {
                    Label(titre, systemImage: Signes.avertissement.glyphe).font(.caption.weight(.semibold))
                    ForEach(frise.avertissements.dropFirst(), id: \.self) { texte in
                        Text(texte).font(.caption2)
                    }
                }
                .foregroundStyle(Teinte.avertissement.couleur)
            }
            PiedView(pied: frise.pied, marge: 0)
        }
    }
}
