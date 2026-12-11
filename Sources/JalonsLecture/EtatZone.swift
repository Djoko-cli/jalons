import Foundation

/// Une feuille de route publiée par un Mac : l'enregistrement `Feuille` de la zone, sans rien décoder.
public struct FeuilleLue: Codable, Sendable, Equatable {
    public var nom: String
    public var format: Int
    public var instantane: Data
    public var mac: String
    public var publieLe: Date
    public init(nom: String, format: Int, instantane: Data, mac: String, publieLe: Date) {
        self.nom = nom
        self.format = format
        self.instantane = instantane
        self.mac = mac
        self.publieLe = publieLe
    }
}

/// Une session qui attend : l'enregistrement `Attente` de la zone.
public struct AttenteLue: Codable, Sendable, Equatable {
    public var nom: String
    public var feuille: String
    public var titreFeuille: String
    public var question: String
    public var depuis: Date
    public var mac: String
    public init(nom: String, feuille: String, titreFeuille: String, question: String, depuis: Date, mac: String) {
        self.nom = nom
        self.feuille = feuille
        self.titreFeuille = titreFeuille
        self.question = question
        self.depuis = depuis
        self.mac = mac
    }
}

/// Une alerte en place : l'enregistrement `Alerte` de la zone. Seul son nom (`alerte-<ms>`) sert, au retrait de sa notification.
public struct AlerteLue: Codable, Sendable, Equatable {
    public var nom: String
    public init(nom: String) { self.nom = nom }
}

public enum EnregistrementZone: Codable, Sendable, Equatable {
    case feuille(FeuilleLue)
    case attente(AttenteLue)
    case alerte(AlerteLue)
}

/// Les enregistrements de la zone, par nom d'enregistrement : ce que le cache garde et ce que la liste lit.
public struct EtatZone: Codable, Sendable, Equatable {
    public private(set) var feuilles: [String: FeuilleLue]
    public private(set) var attentes: [String: AttenteLue]
    public private(set) var alertes: [String: AlerteLue]

    public init() {
        feuilles = [:]
        attentes = [:]
        alertes = [:]
    }

    /// Un état écrit avant les alertes n'a pas la clé `alertes` : aucune alerte.
    public init(from decodeur: any Decoder) throws {
        let conteneur = try decodeur.container(keyedBy: CodingKeys.self)
        feuilles = try conteneur.decode([String: FeuilleLue].self, forKey: .feuilles)
        attentes = try conteneur.decode([String: AttenteLue].self, forKey: .attentes)
        alertes = try conteneur.decodeIfPresent([String: AlerteLue].self, forKey: .alertes) ?? [:]
    }

    /// Les modifications d'abord, puis les suppressions ; un nom inconnu ne change rien.
    public mutating func appliquer(modifies: [EnregistrementZone], supprimes: [String]) {
        for enregistrement in modifies {
            switch enregistrement {
            case .feuille(let feuille): feuilles[feuille.nom] = feuille
            case .attente(let attente): attentes[attente.nom] = attente
            case .alerte(let alerte): alertes[alerte.nom] = alerte
            }
        }
        for nom in supprimes {
            feuilles[nom] = nil
            attentes[nom] = nil
            alertes[nom] = nil
        }
    }

    public mutating func vider() {
        feuilles = [:]
        attentes = [:]
        alertes = [:]
    }
}
