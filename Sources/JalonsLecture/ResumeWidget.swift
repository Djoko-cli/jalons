import Foundation
import JalonsCore
import JalonsSnapshot

public enum CentreAnneau: Sendable, Equatable { case attentes(Int), avertissement, finie, phase(Int), aucun }
public enum LigneAttentes: Sendable, Equatable { case nombre(Int), rien, sessionsInconnues }
public enum EtatPrincipale: Sendable, Equatable {
    case lisible(resume: String, avancement: Double, finie: Bool), echec(String), formatPlusRecent, illisible
}

public struct PrincipaleWidget: Sendable, Equatable {
    public var nom: String
    public var titre: String
    public var etat: EtatPrincipale
}

public struct AttenteWidget: Sendable, Equatable, Identifiable {
    public var id: String
    public var feuille: String
    public var titreFeuille: String
    public var age: String
    public var question: String
    public var relecture: Bool
}

public struct AutreFeuilleWidget: Sendable, Equatable, Identifiable {
    public var id: String
    public var titre: String
    public var resume: String
    public var avancement: Double
    public var finie: Bool
}

public struct HeureWidget: Sendable, Equatable {
    public var texte: String
    public var avertit: Bool
}

public struct ResumeWidget: Sendable, Equatable {
    public var vide: RaisonVide?
    public var principale: PrincipaleWidget?
    public var centre: CentreAnneau
    public var ligneAttentes: LigneAttentes
    public var attentes: [AttenteWidget]
    public var autres: [AutreFeuilleWidget]
    public var heure: HeureWidget?
    public var avertit: Bool
    public var changements: [Date]
}

extension Lecture {
    public static func resumeWidget(_ etat: EtatZone, lien: Lien, maintenant: Date, fuseau: TimeZone = .current) -> ResumeWidget {
        ResumeWidget(vide: nil, principale: nil, centre: .aucun, ligneAttentes: .rien, attentes: [], autres: [],
                     heure: nil, avertit: false, changements: [])
    }
}

public enum TexteWidget {
    public static func attentes(_ ligne: LigneAttentes) -> String { "" }
    public static func principale(_ principale: PrincipaleWidget) -> String { "" }
    public static func vide(_ raison: RaisonVide) -> String { "" }
}
