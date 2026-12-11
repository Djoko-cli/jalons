import Foundation
import JalonsSnapshot
@testable import JalonsLecture

/// Des enregistrements et des instantanés inventés. Fuseau `Asia/Tokyo` : sans heure d'été, et distinct de celui de la machine.
enum Temoin {
    static let fuseau = TimeZone(identifier: "Asia/Tokyo")!

    /// Une date de 2026 construite par composants dans le fuseau du témoin.
    static func date(_ mois: Int, _ jour: Int, _ heure: Int, _ minute: Int) -> Date {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = fuseau
        return calendrier.date(from: DateComponents(year: 2026, month: mois, day: jour, hour: heure, minute: minute))!
    }

    static func attente(_ id: String, depuis: Date = date(12, 4, 9, 0), kind: WaitKind = .question) -> WaitSnapshot {
        WaitSnapshot(id: id, kind: kind, detail: "Question inventée", sessionTitle: "Session inventée", since: depuis)
    }

    static func plan(waits: [WaitSnapshot] = []) -> PlanSnapshot {
        PlanSnapshot(name: "plan-1", title: "Plan inventé", copyName: nil, checked: 1, total: 2, deferred: 0, tasks: [], waits: waits)
    }

    static func phase(_ etat: PhaseState, numero: Int = 1, plans: [PlanSnapshot] = []) -> PhaseSnapshot {
        PhaseSnapshot(number: numero, title: "Phase inventée", state: etat, progress: 0.5, subtitle: "", subtitleIsWarning: false,
                      plans: plans, unreadablePlans: [])
    }

    static func instantane(cle: String = "cle-1", rang: Int = 0, titre: String = "Feuille inventée", failure: String? = nil,
                           progression: Double = 0.25, resume: String = "1 tâche sur 4",
                           phases: [PhaseSnapshot] = [], sessions: SessionsState = .read,
                           attentes: [WaitSnapshot] = [], renvoi: WaitPointerSnapshot? = nil) -> RoadmapSnapshot {
        RoadmapSnapshot(format: 1, key: cle, rank: rang, title: titre, specName: "spec-inventee", computedAt: date(12, 4, 16, 0),
                        failure: failure, progress: progression, summary: resume, headline: nil, phases: phases, warnings: [],
                        sessions: sessions, notices: [], waits: attentes, pointer: renvoi)
    }

    static func renvoi() -> WaitPointerSnapshot {
        WaitPointerSnapshot(homeKey: "cle-ailleurs", text: "1 attente du dépôt sur la frise « Ailleurs »", kind: .question, count: 1)
    }

    /// Une feuille dont l'instantané est encodé comme le fait le Mac.
    static func feuille(_ nom: String, mac: String = "MAC-1", publieLe: Date = date(12, 4, 16, 5), format: Int = 1,
                        instantane snapshot: RoadmapSnapshot? = nil) -> FeuilleLue {
        FeuilleLue(nom: nom, format: format, instantane: try! (snapshot ?? instantane()).encoded(), mac: mac, publieLe: publieLe)
    }

    static func feuille(_ nom: String, mac: String = "MAC-1", publieLe: Date = date(12, 4, 16, 5), format: Int = 1,
                        json: String) -> FeuilleLue {
        FeuilleLue(nom: nom, format: format, instantane: Data(json.utf8), mac: mac, publieLe: publieLe)
    }

    static func attenteLue(_ nom: String, feuille: String, depuis: Date = date(12, 4, 14, 0), mac: String = "MAC-1") -> AttenteLue {
        AttenteLue(nom: nom, feuille: feuille, titreFeuille: "Feuille inventée", question: "Question inventée ?", depuis: depuis, mac: mac)
    }

    static func alerteLue(_ nom: String) -> AlerteLue { AlerteLue(nom: nom) }

    static func etat(_ feuilles: [FeuilleLue] = [], attentes: [AttenteLue] = [], alertes: [AlerteLue] = []) -> EtatZone {
        var etat = EtatZone()
        etat.appliquer(modifies: feuilles.map(EnregistrementZone.feuille) + attentes.map(EnregistrementZone.attente)
                       + alertes.map(EnregistrementZone.alerte), supprimes: [])
        return etat
    }
}

extension ContenuLigne {
    /// La pastille violette d'une ligne, quand elle en a une.
    var attend: Bool? {
        switch self {
        case .lisible(_, _, _, let attend): attend
        case .echec(_, let attend): attend
        case .formatPlusRecent, .illisible: nil
        }
    }
}
