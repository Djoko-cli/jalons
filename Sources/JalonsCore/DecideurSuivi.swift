import Foundation
import JalonsSnapshot

/// Ce que le Mac sait du suivi d'un jeton : le dernier état accepté par APNs (`calculeLe` à 0), l'heure de l'envoi, la
/// reprise après un refus passager, et si le suivi est clos.
public struct MemoireSuivi: Sendable, Equatable {
    public var jeton: String
    public var dernierEtat: EtatSuivi?
    public var envoyeLe: Date?
    public var reprendreLe: Date?
    public var finie: Bool
    public var arretee: Bool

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
    public static func decider(_ demande: DemandeSuivi, etat: EtatSuivi, attenteDepuis: Date?, memoire: MemoireSuivi?,
                               maintenant: Date) -> EnvoiSuivi? {
        nil
    }

    public static func prochainInstant(_ demande: DemandeSuivi, etat: EtatSuivi, attenteDepuis: Date?,
                                       memoire: MemoireSuivi?, maintenant: Date) -> Date? {
        nil
    }

    public static func apres(_ envoi: EnvoiSuivi, reponse: ReponseAPNs, memoire: MemoireSuivi?, jeton: String,
                             maintenant: Date) -> MemoireSuivi {
        memoire ?? MemoireSuivi(jeton: jeton)
    }
}
