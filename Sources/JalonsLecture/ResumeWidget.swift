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
    public var depuis: Date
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

/// La cause de chaque triangle : la vue le pose sur la ligne de sa cause, jamais ailleurs.
public struct CausesAvertissement: Sendable, Equatable {
    /// Publication ancienne, ou lien `.injoignable` ou `.compteAbsent`.
    public var heure: Bool
    /// Une feuille publiée dit ses sessions illisibles.
    public var sessions: Bool
    /// Deux Mac, ou principale en échec, illisible ou au format plus récent.
    public var principale: Bool

    public init(heure: Bool, sessions: Bool, principale: Bool) {
        self.heure = heure
        self.sessions = sessions
        self.principale = principale
    }
}

public struct ResumeWidget: Sendable, Equatable {
    public var vide: RaisonVide?
    public var principale: PrincipaleWidget?
    public var centre: CentreAnneau
    public var ligneAttentes: LigneAttentes
    public var attentes: [AttenteWidget]
    /// Vrai quand l'état porte au moins une attente et que toutes sont des relectures (le Mac montre alors les lunettes,
    /// `Presentation.waitGlyph(kinds:)`). Le genre se lit dans l'instantané de la feuille de l'attente ; une attente inconnue
    /// de l'instantané compte comme une question.
    public var queDesRelectures: Bool
    public var autres: [AutreFeuilleWidget]
    public var heure: HeureWidget?
    public var avertit: Bool
    public var causes: CausesAvertissement
    /// Instants où le résumé change sans lecture, croissants : une seconde après le seuil d'une heure (le seuil est strict),
    /// puis minuit si l'heure s'affiche sous la forme du jour même.
    public var changements: [Date]
}

extension Lecture {
    /// Ce qu'un widget montre : la principale, le centre de l'anneau, les attentes, l'heure de la publication
    /// (la plus récente de toutes les feuilles, illisibles comprises).
    /// Une logique pure : le fournisseur de widgets ne fait que la lire.
    public static func resumeWidget(_ etat: EtatZone, lien: Lien, maintenant: Date, fuseau: TimeZone = .current) -> ResumeWidget {
        let liste = Lecture.liste(etat, lien: lien, maintenant: maintenant, fuseau: fuseau)
        let premiere = liste.groupes.first?.lignes.first
        let principale = premiere.map { PrincipaleWidget(nom: $0.id, titre: $0.titre, etat: etatPrincipale($0.contenu)) }
        let instantanePrincipale = premiere.flatMap { instantane(etat.feuilles[$0.id]) }

        // Toutes les attentes de l'état, feuille absente comprise.
        let nombre = etat.attentes.count
        let ligneAttentes: LigneAttentes = nombre > 0 ? .nombre(nombre) : (liste.sessionsIllisibles ? .sessionsInconnues : .rien)

        let queDesRelectures = nombre > 0 && etat.attentes.values.allSatisfy {
            porteUneRelecture(instantane(etat.feuilles[$0.feuille]), attente: $0.nom)
        }

        let attentes = etat.attentes.values
            .sorted { ($1.depuis, $0.nom) < ($0.depuis, $1.nom) }
            .prefix(2)
            .map { attente in
                AttenteWidget(id: attente.nom, feuille: attente.feuille, titreFeuille: attente.titreFeuille,
                              depuis: attente.depuis, question: attente.question,
                              relecture: porteUneRelecture(instantane(etat.feuilles[attente.feuille]), attente: attente.nom))
            }

        let autres: [AutreFeuilleWidget] = liste.groupes.flatMap(\.lignes)
            .filter { $0.id != premiere?.id }
            .compactMap { ligne in
                guard case .lisible(let resume, let avancement, let finie, _) = ligne.contenu else { return nil }
                return AutreFeuilleWidget(id: ligne.id, titre: ligne.titre, resume: resume, avancement: avancement, finie: finie)
            }
        let publication = etat.feuilles.values.map(\.publieLe).max()
        let heure = publication.map { publication -> HeureWidget in
            let ancienne = maintenant.timeIntervalSince(publication) > seuilAncienne
            let quand = Self.heure(publication, maintenant: maintenant, fuseau: fuseau)
            return HeureWidget(texte: ancienne ? "publié " + quand : quand, avertit: ancienne)
        }

        var principaleEnDefaut = false
        var finie = false
        if let principale {
            switch principale.etat {
            case .lisible(_, _, let f): finie = f
            case .echec, .formatPlusRecent, .illisible: principaleEnDefaut = true
            }
        }
        let causes = CausesAvertissement(heure: heure?.avertit == true || Lecture.suffixe(lien) != nil,
                                         sessions: liste.sessionsIllisibles,
                                         principale: liste.deuxMac || principaleEnDefaut)
        let avertit = causes.heure || causes.sessions || causes.principale

        let centre: CentreAnneau
        if nombre > 0 {
            centre = .attentes(nombre)
        } else if avertit {
            centre = .avertissement
        } else if finie {
            centre = .finie
        } else if let phase = instantanePrincipale?.phases.first(where: { $0.state == .current }) {
            // La première phase `current` est la courante, comme dans le résumé : le Mac publie les phases dans l'ordre de
            // la feuille, et toutes celles qui précèdent la courante sont finies (`Roadmap.status(of:)`).
            centre = .phase(phase.number)
        } else {
            centre = .aucun
        }

        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = fuseau
        var changements: [Date] = []
        if let publication {
            let heureAncienne = publication.addingTimeInterval(seuilAncienne + 1)
            if heureAncienne > maintenant { changements.append(heureAncienne) }
            if calendrier.isDate(publication, inSameDayAs: maintenant),
               let minuit = calendrier.date(byAdding: .day, value: 1, to: calendrier.startOfDay(for: maintenant)) {
                changements.append(minuit)
            }
        }

        return ResumeWidget(vide: liste.vide, principale: principale, centre: centre, ligneAttentes: ligneAttentes,
                            attentes: Array(attentes), queDesRelectures: queDesRelectures, autres: Array(autres.prefix(3)), heure: heure, avertit: avertit,
                            causes: causes,
                            changements: changements.sorted())
    }

    private static func etatPrincipale(_ contenu: ContenuLigne) -> EtatPrincipale {
        switch contenu {
        case .lisible(let resume, let avancement, let finie, _): .lisible(resume: resume, avancement: avancement, finie: finie)
        case .echec(let texte, _): .echec(texte)
        case .formatPlusRecent: .formatPlusRecent
        case .illisible: .illisible
        }
    }

    private static func instantane(_ feuille: FeuilleLue?) -> RoadmapSnapshot? {
        guard let feuille, case .success(let instantane) = RoadmapSnapshot.decode(feuille.instantane, recordFormat: feuille.format) else { return nil }
        return instantane
    }

    /// Vrai si l'instantané porte, sur la feuille ou sur un de ses plans, une attente de ce nom de genre relecture.
    private static func porteUneRelecture(_ instantane: RoadmapSnapshot?, attente nom: String) -> Bool {
        guard let instantane else { return false }
        let attentes = instantane.waits + instantane.phases.flatMap(\.plans).flatMap(\.waits)
        return attentes.contains { $0.id == nom && $0.kind == .review }
    }
}

public enum TexteWidget {
    /// `courte` : la forme du widget rectangulaire, « 3 plans en attente », qui tient avec le triangle (choix de Djoko,
    /// banc de la 6b) ; les autres familles gardent « 3 plans vous attendent ».
    public static func attentes(_ ligne: LigneAttentes, courte: Bool = false) -> String {
        switch ligne {
        case .nombre(1): courte ? "1 plan en attente" : "1 plan vous attend"
        case .nombre(let n): courte ? "\(n) plans en attente" : "\(n) plans vous attendent"
        case .rien: "Rien ne vous attend"
        case .sessionsInconnues: "Sessions : état inconnu"
        }
    }

    public static func principale(_ principale: PrincipaleWidget) -> String {
        switch principale.etat {
        case .lisible(let resume, _, _): "\(principale.titre) · \(resume)"
        case .echec: "\(principale.titre) · en échec"
        case .formatPlusRecent: "\(principale.titre) · format plus récent"
        case .illisible: "\(principale.titre) · illisible"
        }
    }

    public static func vide(_ raison: RaisonVide) -> String {
        switch raison {
        case .premiereLecture: "Ouvrez Jalons"
        case .compteAbsent: "Compte iCloud absent"
        case .injoignable: "iCloud injoignable"
        case .rienPublie: "Rien de publié par le Mac"
        }
    }
}
