import Foundation
import JalonsCore
import JalonsSnapshot

/// Une Activité en cours, vue par la réconciliation.
public struct ActiviteVue: Sendable, Equatable {
    public var id: String
    public var feuille: String
    public var plan: String
    public var aUnJeton: Bool
    public var debut: Date
    public var etatPublie: EtatSuivi?

    public init(id: String, feuille: String, plan: String, aUnJeton: Bool, debut: Date, etatPublie: EtatSuivi?) {
        self.id = id
        self.feuille = feuille
        self.plan = plan
        self.aUnJeton = aUnJeton
        self.debut = debut
        self.etatPublie = etatPublie
    }
}

public enum ActionSuivi: Sendable, Equatable {
    case terminer(id: String, immediate: Bool), deposer(id: String), retirer
}

/// Une Activité encore affichée, vivante ou finie (tuile gardée à l'écran verrouillé).
public struct ActiviteAffichee: Sendable, Equatable {
    public var id: String
    public var vivante: Bool

    public init(id: String, vivante: Bool) {
        self.id = id
        self.vivante = vivante
    }
}

/// Pourquoi un « Suivre » n'a pas pu démarrer, et le texte de l'alerte.
public enum EchecSuivi: Sendable, Equatable {
    case etatIntrouvable, activiteRefusee, activiteImpossible

    /// Ce que dit iOS quand `Activity.request` échoue : `refuseParLUtilisateur` vaut vrai pour `.denied`, et seulement
    /// pour lui ; une limite atteinte ou une demande mal formée est une autre panne.
    public static func apresEchecDeDemande(refuseParLUtilisateur: Bool) -> EchecSuivi {
        refuseParLUtilisateur ? .activiteRefusee : .activiteImpossible
    }

    public static let titre = "Le suivi n'a pas pu démarrer"

    public var raison: String {
        switch self {
        case .etatIntrouvable: return "Le plan est introuvable dans l'état publié par le Mac."
        case .activiteRefusee: return "L'Activité en direct a été refusée. Autorisez-la dans les Réglages de l'iPhone."
        case .activiteImpossible: return "iOS n'a pas pu lancer l'Activité en direct (trop d'Activités en cours ou demande invalide). Réessayez dans un moment."
        }
    }
}

/// L'accord de ce qui tourne sur l'iPhone (les Activités) avec le réglage et la demande déposée. Fonctions pures : l'app
/// les applique. L'iPhone ne décide rien de l'état : la fin locale lit l'état publié par le Mac.
public enum ReconciliationSuivi {
    /// Le réglage « Suivre un plan en direct » : absent ou d'un autre type, il est coupé.
    public static func reglageActif(_ valeur: Any?) -> Bool { valeur as? Bool ?? false }

    /// Les actions, dans l'ordre : réglage coupé, puis toutes les Activités sauf la plus récente, puis la fin ou le dépôt de
    /// la dernière, puis le retrait d'une demande sans Activité.
    public static func actions(reglage: Bool, activites: [ActiviteVue], depot: String?, maintenant: Date) -> [ActionSuivi] {
        guard reglage else {
            let fins = activites.map { ActionSuivi.terminer(id: $0.id, immediate: true) }
            return depot == nil ? fins : fins + [.retirer]
        }
        guard let recente = activites.enumerated().max(by: { $0.element.debut < $1.element.debut })?.element else {
            return depot == nil ? [] : [.retirer]
        }
        var actions = activites.filter { $0.id != recente.id }.map { ActionSuivi.terminer(id: $0.id, immediate: true) }
        if estFinie(recente, maintenant: maintenant) {
            actions += [.terminer(id: recente.id, immediate: false), .retirer]
        } else if recente.aUnJeton {
            actions.append(.deposer(id: recente.id))
        }
        return actions
    }

    /// La fin d'une Activité : la demande ne se retire que si aucune autre ne tourne (la fin de l'ancienne n'efface jamais
    /// la demande de la nouvelle).
    public static func surFin(_ finie: String, enCours: [ActiviteVue]) -> ActionSuivi? {
        enCours.contains { $0.id != finie } ? nil : .retirer
    }

    /// Au nouveau suivi : les identifiants de toutes les autres Activités affichées, vivantes ou finies, à terminer avec
    /// le retrait immédiat. Jamais la nouvelle.
    public static func retraitsAuNouveauSuivi(affichees: [ActiviteAffichee], nouvelle: String) -> [String] {
        affichees.filter { $0.id != nouvelle }.map(\.id)
    }

    /// Ce que devient la mémoire du dépôt après l'exécution d'une action.
    public static func depotApres(_ action: ActionSuivi, reussie: Bool, depot: String?) -> String? {
        switch action {
        case .deposer(let id): return reussie ? id : depot
        case .retirer: return reussie ? nil : depot
        case .terminer: return depot
        }
    }

    /// De l'état lu dans l'instantané de la feuille et du contenu de l'Activité, le plus récent par `calculeLe` : le contenu
    /// quand l'état lu manque. Un état daté de l'iPhone ne naît jamais ici.
    public static func leplusRecent(publie: EtatSuivi?, contenu: EtatSuivi) -> EtatSuivi {
        guard let publie, publie.calculeLe > contenu.calculeLe else { return contenu }
        return publie
    }

    /// L'état de fin d'une Activité terminée localement, ou nil si aucune fin locale ne s'impose. Il part du plus récent
    /// de l'état lu et du contenu : une fin (`fini`, `introuvable`, `arrete`) reste telle quelle ; à la durée maximale ou
    /// après, l'état devient `arrete` en gardant son `calculeLe` : l'Activité ne montre jamais une heure que le Mac n'a
    /// pas donnée.
    public static func etatDeFin(publie: EtatSuivi?, contenu: EtatSuivi, debut: Date, maintenant: Date) -> EtatSuivi? {
        var depart = leplusRecent(publie: publie, contenu: contenu)
        switch depart.etape {
        case .fini, .introuvable, .arrete: return depart
        default: break
        }
        guard maintenant >= debut.addingTimeInterval(Suivi.dureeMaximale) else { return nil }
        depart.etape = .arrete
        return depart
    }

    private static func estFinie(_ activite: ActiviteVue, maintenant: Date) -> Bool {
        switch activite.etatPublie?.etape {
        case .fini?, .introuvable?, .arrete?: return true
        default: return maintenant >= activite.debut.addingTimeInterval(Suivi.dureeMaximale)
        }
    }
}
