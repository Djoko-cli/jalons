import ActivityKit
import Foundation
import JalonsCore
import JalonsLecture
import JalonsSnapshot
import Observation

/// L'Activité « suivre un plan » côté iPhone : démarrage, jeton, dépôt de la demande, fin. L'iPhone ne décide rien de l'état :
/// il applique celui du Mac. Le jeton d'une Activité ne vit qu'en mémoire et dans l'enregistrement `suivi` : le groupe d'apps
/// ne garde que l'identifiant de l'Activité, et le journal que des comptes et des codes. `depot` est nil en mode `-fixture`
/// (aucun CloudKit).
@MainActor @Observable
final class ModeleActivite {
    struct Suivie: Equatable {
        var feuille: String
        var plan: String
        var libelle: String
    }

    /// Le suivi en cours, pour les Réglages et la frise.
    private(set) var enCours: Suivie?
    /// Faux quand l'iPhone refuse les Activités en direct.
    private(set) var autorisees = ActivityAuthorizationInfo().areActivitiesEnabled

    @ObservationIgnored private let modele: ModeleZone
    @ObservationIgnored private let depot: (any DepotZone)?
    @ObservationIgnored private let environnement: EnvironnementAPNs
    @ObservationIgnored private let reglage: @MainActor () -> Bool
    @ObservationIgnored private let defauts: UserDefaults
    @ObservationIgnored private var jetons: [String: String] = [:]
    @ObservationIgnored private var observees: [String: [Task<Void, Never>]] = [:]
    @ObservationIgnored private var surveillance: Task<Void, Never>?

    private static let cleDepot = "activiteDeposee"

    init(modele: ModeleZone, depot: (any DepotZone)?, environnement: EnvironnementAPNs,
         reglage: @escaping @MainActor () -> Bool) {
        self.modele = modele
        self.depot = depot
        self.environnement = environnement
        self.reglage = reglage
        defauts = UserDefaults(suiteName: Journal.groupe) ?? .standard
    }

    /// L'environnement de push de ce build : la clé `JalonsEnvironnementAPNs` de l'`Info.plist`, production à défaut.
    static var environnementDuBuild: EnvironnementAPNs {
        (Bundle.main.object(forInfoDictionaryKey: "JalonsEnvironnementAPNs") as? String).flatMap(EnvironnementAPNs.init) ?? .production
    }

    // MARK: - Interface

    /// Démarre la nouvelle Activité (état initial : celui du Mac à l'heure de sa publication), puis termine toutes les
    /// autres, vivantes ou finies encore affichées. Rend la raison de l'échec, ou nil : la frise la présente.
    func suivre(nom: String, titreFeuille: String, plan: String) async -> EchecSuivi? {
        guard let mac = modele.macDeFeuille(nom: nom), let etat = modele.etatSuivi(nom: nom, plan: plan) else {
            journal("echec etape=etat")
            return .etatIntrouvable
        }
        let attributs = AttributsSuivi(titreFeuille: Suivi.titre(titreFeuille), feuille: nom, plan: plan, mac: mac, debut: Date())
        let contenu = ActivityContent(state: etat, staleDate: Date(timeIntervalSince1970: etat.calculeLe + Suivi.peremption))
        let activite: Activity<AttributsSuivi>
        do {
            activite = try Activity.request(attributes: attributs, content: contenu, pushType: .token)
        } catch {
            journal("echec etape=demarrage code=\((error as NSError).code)")
            // Seul `.denied` envoie aux Réglages ; une limite atteinte ou une demande mal formée est une autre panne.
            var refus = false
            if case .denied? = error as? ActivityAuthorizationError { refus = true }
            return EchecSuivi.apresEchecDeDemande(refuseParLUtilisateur: refus)
        }
        journal("demarree")
        observer(activite)
        let affichees = Activity<AttributsSuivi>.activities.filter { $0.activityState != .dismissed }
            .map { ActiviteAffichee(id: $0.id, vivante: vivante($0)) }
        for id in ReconciliationSuivi.retraitsAuNouveauSuivi(affichees: affichees, nouvelle: activite.id) {
            await Self.terminer(id: id, contenu: nil, politique: .immediate)
        }
        actualiser()
        return nil
    }

    /// Termine toute Activité, puis retire la demande.
    func arreter() async {
        for id in Activity<AttributsSuivi>.activities.map(\.id) { await Self.terminer(id: id, contenu: nil, politique: .immediate) }
        await retirer()
        actualiser()
    }

    /// Le réglage change : l'Activité et la demande s'accordent aussitôt.
    func regler(_ actif: Bool) async {
        journal("reglage=\(actif ? "actif" : "coupe")")
        await reconcilier()
    }

    /// Accorde ce qui tourne au réglage et à la demande déposée (I8), au lancement et à chaque passage au premier plan.
    func reconcilier() async {
        surveiller()
        for activite in Activity<AttributsSuivi>.activities where vivante(activite) { observer(activite) }
        let actions = ReconciliationSuivi.actions(reglage: reglage(), activites: vues(), depot: defauts.string(forKey: Self.cleDepot),
                                                  maintenant: Date())
        journal("reconciliation actions=\(actions.count)")
        await appliquer(actions)
        actualiser()
    }

    // MARK: - Les actions

    private func appliquer(_ actions: [ActionSuivi]) async {
        for action in actions {
            switch action {
            case .terminer(let id, let immediate):
                guard let activite = Activity<AttributsSuivi>.activities.first(where: { $0.id == id }) else { continue }
                let publie = modele.etatSuivi(nom: activite.attributes.feuille, plan: activite.attributes.plan)
                let contenu = activite.content.state
                let recent = ReconciliationSuivi.leplusRecent(publie: publie, contenu: contenu)
                let fin = immediate ? recent : (ReconciliationSuivi.etatDeFin(publie: publie, contenu: contenu,
                                                                              debut: activite.attributes.debut, maintenant: Date()) ?? recent)
                let politique: ActivityUIDismissalPolicy = immediate ? .immediate : .after(Date().addingTimeInterval(Suivi.retrait))
                await Self.terminer(id: id, contenu: ActivityContent(state: fin, staleDate: nil), politique: politique)
            case .deposer(let id):
                await deposer(id: id)
            case .retirer:
                await retirer()
            }
        }
    }

    /// La fin se demande hors de l'acteur principal : l'Activité se retrouve par son identifiant, jamais envoyée d'un fil à l'autre.
    private nonisolated static func terminer(id: String, contenu: ActivityContent<EtatSuivi>?,
                                             politique: ActivityUIDismissalPolicy) async {
        guard let activite = Activity<AttributsSuivi>.activities.first(where: { $0.id == id }) else { return }
        await activite.end(contenu, dismissalPolicy: politique)
    }

    private func deposer(id: String) async {
        guard let depot, let jeton = jetons[id],
              let activite = Activity<AttributsSuivi>.activities.first(where: { $0.id == id }) else { return }
        let a = activite.attributes
        guard let demande = DemandeSuivi.valide(jeton: jeton, feuille: a.feuille, mac: a.mac, plan: a.plan, debut: a.debut,
                                                environnement: environnement.rawValue, activite: id) else {
            journal("jeton octets=\(jeton.utf8.count / 2) depot=echec erreur=invalide")
            return
        }
        do {
            try await depot.deposerSuivi(demande)
            memoriser(.deposer(id: id), reussie: true)
            journal("jeton octets=\(jeton.utf8.count / 2) depot=ok")
        } catch {
            memoriser(.deposer(id: id), reussie: false)
            journal("jeton octets=\(jeton.utf8.count / 2) depot=echec erreur=\(Self.code(error))")
        }
    }

    /// La clé du dépôt ne s'écrit que par `depotApres`, après l'action.
    private func memoriser(_ action: ActionSuivi, reussie: Bool) {
        let apres = ReconciliationSuivi.depotApres(action, reussie: reussie, depot: defauts.string(forKey: Self.cleDepot))
        if let apres { defauts.set(apres, forKey: Self.cleDepot) } else { defauts.removeObject(forKey: Self.cleDepot) }
    }

    private func retirer() async {
        guard let depot else {
            memoriser(.retirer, reussie: true)
            return
        }
        do {
            try await depot.retirerSuivi()
            memoriser(.retirer, reussie: true)
        } catch {
            memoriser(.retirer, reussie: false)
            journal("retrait=echec erreur=\(Self.code(error))")
        }
    }

    // MARK: - Ce qui tourne

    private func vivante(_ activite: Activity<AttributsSuivi>) -> Bool {
        activite.activityState != .ended && activite.activityState != .dismissed
    }

    private func vues() -> [ActiviteVue] {
        Activity<AttributsSuivi>.activities.filter(vivante).map { activite in
            let a = activite.attributes
            return ActiviteVue(id: activite.id, feuille: a.feuille, plan: a.plan, aUnJeton: jetons[activite.id] != nil, debut: a.debut,
                               etatPublie: modele.etatSuivi(nom: a.feuille, plan: a.plan))
        }
    }

    private func observer(_ activite: Activity<AttributsSuivi>) {
        let id = activite.id
        guard observees[id] == nil else { return }
        let suiviJetons = Task { @MainActor [weak self] in
            for await jeton in activite.pushTokenUpdates { await self?.jetonRecu(jeton, id: id) }
        }
        let suiviEtats = Task { @MainActor [weak self] in
            for await etat in activite.activityStateUpdates where etat == .ended || etat == .dismissed {
                await self?.fin(id: id, etat: etat)
                break
            }
        }
        observees[id] = [suiviJetons, suiviEtats]
    }

    private func jetonRecu(_ jeton: Data, id: String) async {
        jetons[id] = jeton.map { String(format: "%02x", $0) }.joined()
        await deposer(id: id)
    }

    /// `ended` ou `dismissed` : la demande ne se retire que si aucune autre Activité ne tourne.
    private func fin(id: String, etat: ActivityState) async {
        journal("fin etat=\(etat == .ended ? "ended" : "dismissed")")
        jetons[id] = nil
        // La tâche des états est celle qui appelle `fin` : elle s'arrête d'elle-même, et l'annuler couperait le retrait de
        // la demande qui suit. Celle des jetons ne s'arrête jamais seule.
        observees[id]?.first?.cancel()
        observees[id] = nil
        if let action = ReconciliationSuivi.surFin(id, enCours: vues().filter { $0.id != id }) { await appliquer([action]) }
        actualiser()
    }

    /// Le suivi montré aux Réglages et à la frise : l'Activité vivante la plus récente.
    private func actualiser() {
        guard let activite = Activity<AttributsSuivi>.activities.filter(vivante).max(by: { $0.attributes.debut < $1.attributes.debut }) else {
            enCours = nil
            return
        }
        let a = activite.attributes
        let libelle = modele.frise(nom: a.feuille)?.plansSuivables.first { $0.nom == a.plan }?.libelle
            ?? Suivi.libellePlan(a.plan).map { "Plan \($0)" } ?? "Plan"
        enCours = Suivie(feuille: a.feuille, plan: a.plan, libelle: libelle)
    }

    private func surveiller() {
        guard surveillance == nil else { return }
        surveillance = Task { @MainActor [weak self] in
            for await actives in ActivityAuthorizationInfo().activityEnablementUpdates { self?.autorisees = actives }
        }
    }

    // MARK: - Journal

    private func journal(_ message: String) { Journal.partage.ecrire("activite", message) }

    /// Le code d'une erreur : jamais son texte.
    private static func code(_ erreur: Error) -> String {
        switch erreur as? ErreurLecture {
        case .passagere(let texte)?, .definitive(let texte)?: return texte.replacingOccurrences(of: " ", with: "_")
        case .jetonPerime?: return "jeton_perime"
        case .zoneAbsente?: return "zone_absente"
        case .compteAbsent?: return "compte_absent"
        case nil: return "inconnue"
        }
    }
}
