import Foundation

/// La lecture commune de la zone, pour l'app, l'extension de notification et les widgets.
public enum LectureZone {
    public struct Resultat: Sendable, Equatable {
        public var etat: EtatZone; public var jeton: Data?
        public var pages: Int; public var modifies: Int; public var supprimes: Int; public var ignores: Int
        public var reprise: Bool    // jeton périmé, relu depuis nil
    }

    /// Ce que lit une lecture avant de rendre quoi que ce soit : une copie, le jeton où elle en est et ses comptes.
    private struct Brouillon {
        var etat: EtatZone
        var jeton: Data?
        var pages = 0, modifies = 0, supprimes = 0, ignores = 0
    }

    /// Lit la zone depuis `jeton` jusqu'à `encore` faux, sur une copie de `etat` ; un jeton périmé relit tout depuis nil.
    /// `surReprise` est appelé à l'instant où le jeton est reconnu périmé, avant la relecture : si elle échoue, l'appelant
    /// a quand même dit qu'elle a eu lieu.
    public static func lire(source: any SourceZone, etat: EtatZone, jeton: Data?,
                            surReprise: (@Sendable () -> Void)? = nil) async throws -> Resultat {
        // Partie de nil, une lecture ne garde rien de l'état reçu : un enregistrement qu'elle ne rend pas disparaît.
        var brouillon = Brouillon(etat: jeton == nil ? EtatZone() : etat, jeton: jeton)
        var reprise = false
        do {
            try await parcourir(source, &brouillon)
        } catch ErreurLecture.jetonPerime {
            reprise = true
            surReprise?()
            brouillon = Brouillon(etat: EtatZone(), jeton: nil, pages: brouillon.pages, modifies: brouillon.modifies,
                                  supprimes: brouillon.supprimes, ignores: brouillon.ignores)
            try await parcourir(source, &brouillon)
        }
        return Resultat(etat: brouillon.etat, jeton: brouillon.jeton, pages: brouillon.pages, modifies: brouillon.modifies,
                        supprimes: brouillon.supprimes, ignores: brouillon.ignores, reprise: reprise)
    }

    /// Appelle la source tant que `encore` est vrai, sur le brouillon seulement.
    private static func parcourir(_ source: any SourceZone, _ brouillon: inout Brouillon) async throws {
        var encore = true
        while encore {
            let page = try await source.changements(depuis: brouillon.jeton)
            brouillon.etat.appliquer(modifies: page.modifies, supprimes: page.supprimes)
            brouillon.jeton = page.jeton
            brouillon.pages += 1
            brouillon.modifies += page.modifies.count
            brouillon.supprimes += page.supprimes.count
            brouillon.ignores += page.ignores
            encore = page.encore
        }
    }

    // MARK: - Ce que le modèle et le rafraîchissement partagé écrivent de même

    /// Une erreur qui n'est pas une `ErreurLecture` devient un échec passager sans texte.
    static func erreurLecture(_ erreur: Error) -> ErreurLecture {
        (erreur as? ErreurLecture) ?? .passagere("erreur=inattendue")
    }

    /// Le nom d'une erreur pour le journal : jamais un titre, une question ni un chemin.
    static func nom(_ erreur: ErreurLecture) -> String {
        switch erreur {
        case .jetonPerime: "jetonPerime"
        case .zoneAbsente: "zoneAbsente"
        case .compteAbsent: "compteAbsent"
        case .passagere(let code): "passagere(\(TexteSource.filtrer(code)))"
        case .definitive(let code): "definitive(\(TexteSource.filtrer(code)))"
        }
    }

    static func millisecondes(depuis debut: ContinuousClock.Instant) -> Int64 {
        let duree = debut.duration(to: .now).components
        return duree.seconds * 1000 + duree.attoseconds / 1_000_000_000_000_000
    }
}
