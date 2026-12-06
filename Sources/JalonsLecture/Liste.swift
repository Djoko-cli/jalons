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
        let analyses = etat.feuilles.values.map(analyser)
        let contenus = Dictionary(analyses.map { ($0.ligne.id, $0.ligne.contenu) }, uniquingKeysWith: { premier, _ in premier })

        let groupes = Dictionary(grouping: analyses, by: \.mac).map { mac, membres in
            let lignes = membres.sorted(by: precede).map(\.ligne)
            return GroupeMac(mac: mac, lignes: lignes,
                             pied: pied(publieLe: lignes.map(\.publieLe).max(), lien: lien, maintenant: maintenant, fuseau: fuseau))
        }.sorted { a, b in
            let (x, y) = (a.lignes.map(\.publieLe).max(), b.lignes.map(\.publieLe).max())
            return x == y ? a.mac < b.mac : (x ?? .distantPast) > (y ?? .distantPast)
        }

        let sansFrise = etat.attentes.values.filter { attente in
            switch contenus[attente.feuille] {
            case nil: true
            case .formatPlusRecent?, .illisible?: true
            default: false
            }
        }.sorted { ($0.depuis, $0.nom) < ($1.depuis, $1.nom) }.map {
            AttenteSansFrise(id: $0.nom, titreFeuille: $0.titreFeuille,
                             enTete: Presentation.waitHeadline(kind: .question, since: $0.depuis, now: maintenant),
                             question: $0.question)
        }

        let sessionsIllisibles = analyses.contains { $0.sessionsIncompletes }

        var vide: RaisonVide?
        if analyses.isEmpty && sansFrise.isEmpty {
            switch lien {
            case .jamaisLu: vide = .premiereLecture
            case .compteAbsent: vide = .compteAbsent
            case .injoignable: vide = .injoignable
            case .lu, .zoneAbsente: vide = .rienPublie
            }
        }

        let pied: Pied
        if !analyses.isEmpty {
            pied = Self.pied(publieLe: analyses.map(\.ligne.publieLe).max(), lien: lien, maintenant: maintenant, fuseau: fuseau)
        } else if !sansFrise.isEmpty {
            pied = Pied(texte: "Aucune feuille publiée par le Mac" + (suffixe(lien) ?? ""), avertit: true)
        } else {
            pied = Self.pied(publieLe: nil, lien: lien, maintenant: maintenant, fuseau: fuseau)
        }

        return Liste(groupes: groupes, deuxMac: groupes.count > 1, attentesSansFrise: sansFrise,
                     sessionsIllisibles: sessionsIllisibles, vide: vide, pied: pied)
    }

    // MARK: - Une ligne

    private struct Analyse {
        var ligne: LigneFeuille
        var mac: String
        var rang: Int?
        var sessionsIncompletes: Bool
    }

    private struct TitreSeul: Decodable { let title: String? }

    private static func analyser(_ feuille: FeuilleLue) -> Analyse {
        let titreLu = (try? JSONDecoder().decode(TitreSeul.self, from: feuille.instantane))?.title.flatMap { $0.isEmpty ? nil : $0 }
        let titreParDefaut = titreLu ?? "Feuille illisible"
        func analyse(_ titre: String, _ contenu: ContenuLigne, rang: Int? = nil, incomplete: Bool = false) -> Analyse {
            Analyse(ligne: LigneFeuille(id: feuille.nom, titre: titre, contenu: contenu,
                                        ouvrable: rang != nil, publieLe: feuille.publieLe),
                    mac: feuille.mac, rang: rang, sessionsIncompletes: incomplete)
        }
        switch RoadmapSnapshot.decode(feuille.instantane, recordFormat: feuille.format) {
        case .failure(.newerFormat(let n)):
            return analyse(titreParDefaut, .formatPlusRecent(n))
        case .failure(.unreadable):
            return analyse(titreParDefaut, .illisible)
        case .success(let instantane):
            let attend = !instantane.waits.isEmpty || instantane.phases.contains { $0.plans.contains { !$0.waits.isEmpty } }
            let contenu: ContenuLigne
            if let echec = instantane.failure {
                contenu = .echec(echec, attend: attend)
            } else {
                let finie = !instantane.phases.isEmpty && instantane.phases.allSatisfy { $0.state == .done }
                contenu = .lisible(resume: instantane.summary, avancement: instantane.progress, finie: finie, attend: attend)
            }
            return analyse(instantane.title, contenu, rang: instantane.rank, incomplete: instantane.sessions == .incomplete)
        }
    }

    /// Le principal d'abord, puis l'ordre du menu : rang, titre, nom. Les lignes sans instantané lisible à la fin, par nom.
    private static func precede(_ a: Analyse, _ b: Analyse) -> Bool {
        switch (a.rang, b.rang) {
        case let (x?, y?):
            if x != y { return x < y }
            if a.ligne.titre != b.ligne.titre { return a.ligne.titre < b.ligne.titre }
            return a.ligne.id < b.ligne.id
        case (_?, nil): return true
        case (nil, _?): return false
        case (nil, nil): return a.ligne.id < b.ligne.id
        }
    }
}
