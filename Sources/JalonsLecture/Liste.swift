import Foundation
import JalonsCore
import JalonsSnapshot

public enum Lien: Sendable, Equatable { case jamaisLu, lu(Date), injoignable(depuis: Date), compteAbsent, zoneAbsente }
public enum RaisonVide: Sendable, Equatable { case premiereLecture, compteAbsent, injoignable, rienPublie }

public enum ContenuLigne: Sendable, Equatable {
    case lisible(resume: String, avancement: Double, finie: Bool, attend: Bool)
    case echec(String, attend: Bool)
    case formatPlusRecent(Int)
    case illisible
}

public struct LigneFeuille: Sendable, Equatable, Identifiable {
    public var id: String
    public var titre: String
    public var contenu: ContenuLigne
    public var ouvrable: Bool
    public var publieLe: Date
}

public struct GroupeMac: Sendable, Equatable {
    public var mac: String
    public var lignes: [LigneFeuille]
    public var pied: Pied
}

public struct AttenteSansFrise: Sendable, Equatable, Identifiable {
    public var id: String
    public var titreFeuille: String
    public var enTete: String
    public var question: String
}

public struct Liste: Sendable, Equatable {
    public var groupes: [GroupeMac]
    public var deuxMac: Bool
    public var attentesSansFrise: [AttenteSansFrise]
    public var sessionsIllisibles: Bool
    public var vide: RaisonVide?
    public var pied: Pied
}

public enum Lecture {
    public static let seuilAncienne: TimeInterval = 3_600

    public static func liste(_ etat: EtatZone, lien: Lien, maintenant: Date, fuseau: TimeZone = .current) -> Liste {
        Liste(groupes: [], deuxMac: false, attentesSansFrise: [], sessionsIllisibles: false, vide: nil,
              pied: Pied(texte: "", avertit: false))
    }

    public static func pied(publieLe: Date?, lien: Lien, maintenant: Date, fuseau: TimeZone = .current) -> Pied {
        Pied(texte: "", avertit: false)
    }
}
