import Foundation
import JalonsSnapshot

/// Ce que le Mac sait du suivi d'un jeton : le dernier état accepté par APNs (`calculeLe` à 0), l'heure de l'envoi, la
/// reprise après un refus passager, et si le suivi est clos.
public struct MemoireSuivi: Sendable, Equatable, CustomStringConvertible, CustomReflectable {
    public var jeton: String
    public var dernierEtat: EtatSuivi?
    public var envoyeLe: Date?
    public var reprendreLe: Date?
    public var finie: Bool
    public var arretee: Bool

    /// Le jeton ne sort ni par `print`, ni par l'interpolation, ni par `dump`.
    public var description: String { "MemoireSuivi" }
    public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }

    public init(jeton: String, dernierEtat: EtatSuivi? = nil, envoyeLe: Date? = nil, reprendreLe: Date? = nil,
                finie: Bool = false, arretee: Bool = false) {
        self.jeton = jeton
        self.dernierEtat = dernierEtat
        self.envoyeLe = envoyeLe
        self.reprendreLe = reprendreLe
        self.finie = finie
        self.arretee = arretee
    }
}

public enum EvenementSuivi: String, Sendable { case update, end }

/// Une push à envoyer : l'événement, l'état, la priorité APNs, la date de péremption de l'Activité, l'expiration chez
/// APNs, le retrait d'une fin et la raison (pour le journal).
public struct EnvoiSuivi: Sendable, Equatable {
    public var evenement: EvenementSuivi
    public var etat: EtatSuivi
    public var priorite: Int
    public var perimeLe: Date
    public var expireLe: Date
    public var retraitLe: Date?
    public var raison: String

    public init(evenement: EvenementSuivi, etat: EtatSuivi, priorite: Int, perimeLe: Date, expireLe: Date,
                retraitLe: Date?, raison: String) {
        self.evenement = evenement
        self.etat = etat
        self.priorite = priorite
        self.perimeLe = perimeLe
        self.expireLe = expireLe
        self.retraitLe = retraitLe
        self.raison = raison
    }
}

/// La décision du Mac : fonctions pures, l'heure en paramètre.
public enum DecideurSuivi {
    /// Après un refus passager d'APNs, le Mac attend 15 minutes.
    private static let reprise: TimeInterval = 900

    /// Ce que le Mac envoie maintenant pour cette demande, ou rien. Les règles se lisent dans l'ordre : une mémoire d'un
    /// autre jeton compte comme absente, un `debut` futur comme maintenant.
    public static func decider(_ demande: DemandeSuivi, etat: EtatSuivi, attenteDepuis: Date?, memoire: MemoireSuivi?,
                               maintenant: Date) -> EnvoiSuivi? {
        let memoire = memoire.flatMap { $0.jeton == demande.jeton ? $0 : nil }
        let debut = min(demande.debut, maintenant)
        let ecoule = maintenant.timeIntervalSince(debut)
        if memoire?.finie == true || memoire?.arretee == true { return nil }
        if let reprendreLe = memoire?.reprendreLe, reprendreLe > maintenant { return nil }
        if ecoule >= Suivi.limiteIOS { return nil }

        func envoi(_ evenement: EvenementSuivi, _ etat: EtatSuivi, _ priorite: Int, _ raison: String) -> EnvoiSuivi {
            let perime = maintenant.addingTimeInterval(Suivi.peremption)
            return EnvoiSuivi(
                evenement: evenement, etat: etat, priorite: priorite, perimeLe: perime,
                expireLe: evenement == .end ? debut.addingTimeInterval(Suivi.limiteIOS) : perime,
                retraitLe: evenement == .end ? maintenant.addingTimeInterval(Suivi.retrait) : nil, raison: raison)
        }

        if ecoule >= Suivi.dureeMaximale {
            var arrete = etat
            arrete.etape = .arrete
            return envoi(.end, arrete, 10, "duree")
        }
        if etat.etape == .fini || etat.etape == .introuvable {
            return envoi(.end, etat, 10, etat.etape == .fini ? "fini" : "introuvable")
        }
        if etat.etape == .attend, let depuis = attenteDepuis,
           maintenant.timeIntervalSince(max(depuis, debut)) >= Suivi.attenteMaximale {
            return envoi(.end, etat, 10, "attente")
        }
        guard let memoire, let dernier = memoire.dernierEtat else { return envoi(.update, etat, 10, "changement") }
        if dernier.etape != etat.etape || dernier.phase != etat.phase || dernier.plan != etat.plan
            || dernier.tache != etat.tache || dernier.taches != etat.taches || dernier.titreTache != etat.titreTache {
            return envoi(.update, etat, 10, "changement")
        }
        if dernier.cochees != etat.cochees || dernier.cases != etat.cases { return envoi(.update, etat, 5, "cases") }
        if let envoye = memoire.envoyeLe, maintenant.timeIntervalSince(envoye) >= Suivi.battement {
            return envoi(.update, etat, 5, "battement")
        }
        return nil
    }

    /// Le plus proche des instants où la décision change sans que rien d'autre ne bouge : fin d'une attente, 7 h 50,
    /// battement, reprise après un refus passager. Nil après une fin ou un arrêt, et quand tout est passé.
    public static func prochainInstant(_ demande: DemandeSuivi, etat: EtatSuivi, attenteDepuis: Date?,
                                       memoire: MemoireSuivi?, maintenant: Date) -> Date? {
        let memoire = memoire.flatMap { $0.jeton == demande.jeton ? $0 : nil }
        if memoire?.finie == true || memoire?.arretee == true { return nil }
        let debut = min(demande.debut, maintenant)
        var candidats = [debut.addingTimeInterval(Suivi.dureeMaximale)]
        if etat.etape == .attend, let depuis = attenteDepuis {
            candidats.append(max(depuis, debut).addingTimeInterval(Suivi.attenteMaximale))
        }
        if let envoye = memoire?.envoyeLe { candidats.append(envoye.addingTimeInterval(Suivi.battement)) }
        if let reprendreLe = memoire?.reprendreLe { candidats.append(reprendreLe) }
        return candidats.filter { $0 > maintenant }.min()
    }

    /// La mémoire après la réponse d'APNs : l'état accepté, un arrêt, une reprise dans 15 minutes, ou rien de changé.
    public static func apres(_ envoi: EnvoiSuivi, reponse: ReponseAPNs, memoire: MemoireSuivi?, jeton: String,
                             maintenant: Date) -> MemoireSuivi {
        var suivi = memoire.flatMap { $0.jeton == jeton ? $0 : nil } ?? MemoireSuivi(jeton: jeton)
        switch reponse {
        case .acceptee:
            var etat = envoi.etat
            etat.calculeLe = 0
            suivi.dernierEtat = etat
            suivi.envoyeLe = maintenant
            suivi.reprendreLe = nil
            suivi.finie = envoi.evenement == .end
        case .jetonInvalide, .definitive:
            suivi.arretee = true
        case .passagere:
            suivi.reprendreLe = maintenant.addingTimeInterval(reprise)
        case .authentification, .cle, .transport:
            break
        }
        return suivi
    }
}
