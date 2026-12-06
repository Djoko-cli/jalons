import Foundation
import JalonsCore
import JalonsLecture
import JalonsSnapshot

/// Les scénarios de `-fixture <nom>` : des enregistrements inventés, aux dates relatives à maintenant, un par état.
/// Un scénario qui part d'un état connu (`ancienne`, `injoignable`) porte le cache que la composition écrit d'abord.
enum Fixtures {
    struct Scenario {
        var source: SourceFixture
        var cache: CacheZone?
    }

    static let noms = ["complet", "deux-mac", "ancienne", "injoignable",
                       "vide-premiere-lecture", "vide-compte", "vide-injoignable", "vide-rien"]

    static let macPrincipal = "Studio-T1"
    static let macSecond = "Portable-T2"
    private static let jeton = Data("jeton-fixture".utf8)

    static func scenario(_ nom: String, maintenant: Date) -> Scenario? {
        let maintenant = Date(timeIntervalSince1970: maintenant.timeIntervalSince1970.rounded(.down))
        func page(_ enregistrements: [EnregistrementZone]) -> Scenario {
            Scenario(source: SourceFixture(reponse: .page(PageZone(modifies: enregistrements, supprimes: [], ignores: 0,
                                                                    jeton: jeton, encore: false))), cache: nil)
        }
        func departDepuisCache(_ enregistrements: [EnregistrementZone], lu: Date, reponse: SourceFixture.Reponse) -> Scenario {
            var etat = EtatZone()
            etat.appliquer(modifies: enregistrements, supprimes: [])
            return Scenario(source: SourceFixture(reponse: reponse), cache: CacheZone(etat: etat, jeton: jeton, luLe: lu))
        }
        switch nom {
        case "complet":
            return page(complet(maintenant))
        case "deux-mac":
            return page([
                .feuille(feuille(mac: macPrincipal, cle: "atelier", rang: 1, titre: "Atelier fictif", avancement: 0.5,
                                 publieLe: maintenant.addingTimeInterval(-300), maintenant: maintenant)),
                .feuille(feuille(mac: macSecond, cle: "atelier", rang: 1, titre: "Atelier fictif", avancement: 0.25,
                                 publieLe: maintenant.addingTimeInterval(-600), maintenant: maintenant)),
                .feuille(feuille(mac: macSecond, cle: "verger", rang: 2, titre: "Verger d'essai", avancement: 1,
                                 publieLe: maintenant.addingTimeInterval(-900), maintenant: maintenant)),
            ])
        case "ancienne":
            let ancienne = feuille(mac: macPrincipal, cle: "atelier", rang: 1, titre: "Atelier fictif", avancement: 0.5,
                                   publieLe: maintenant.addingTimeInterval(-7_200), maintenant: maintenant)
            return departDepuisCache([.feuille(ancienne)], lu: maintenant.addingTimeInterval(-7_200),
                                     reponse: .page(PageZone(modifies: [], supprimes: [], ignores: 0, jeton: jeton, encore: false)))
        case "injoignable":
            let trois: [EnregistrementZone] = [
                .feuille(feuille(mac: macPrincipal, cle: "atelier", rang: 1, titre: "Atelier fictif", avancement: 0.5,
                                 publieLe: maintenant.addingTimeInterval(-600), maintenant: maintenant)),
                .feuille(feuille(mac: macPrincipal, cle: "verger", rang: 2, titre: "Verger d'essai", avancement: 1,
                                 publieLe: maintenant.addingTimeInterval(-600), maintenant: maintenant)),
                .feuille(feuille(mac: macPrincipal, cle: "phare", rang: 3, titre: "Chantier du phare", avancement: 0.75,
                                 publieLe: maintenant.addingTimeInterval(-600), maintenant: maintenant)),
            ]
            return departDepuisCache(trois, lu: maintenant.addingTimeInterval(-600), reponse: .erreur(.passagere("reseau=coupe")))
        case "vide-premiere-lecture":
            return Scenario(source: SourceFixture(reponse: .attend(3_600)), cache: nil)
        case "vide-compte":
            return Scenario(source: SourceFixture(reponse: .erreur(.compteAbsent)), cache: nil)
        case "vide-injoignable":
            return Scenario(source: SourceFixture(reponse: .erreur(.passagere("reseau=coupe"))), cache: nil)
        case "vide-rien":
            return page([])
        default:
            return nil
        }
    }

    // MARK: - complet

    /// Cinq feuilles (finie ; en cours avec attentes de plan, de feuille et renvoi, sessions illisibles ; en échec ;
    /// format plus récent ; illisible), et une attente sans feuille.
    private static func complet(_ maintenant: Date) -> [EnregistrementZone] {
        let publie = maintenant.addingTimeInterval(-300)
        let enCours = feuille(
            mac: macPrincipal, cle: "atelier", rang: 1, titre: "Atelier fictif", avancement: 0.5, publieLe: publie,
            maintenant: maintenant, sessions: .incomplete,
            phases: [phase(1, "Fondations", .done, 1, plans: [plan("plan-1", "Premier plan", 4, 4)]),
                     phase(2, "Charpente", .current, 0.5,
                           plans: [plan("plan-2", "Second plan", 2, 4,
                                        attentes: [attente("attente-plan", .review, "Relire la charpente", "Session B",
                                                           depuis: maintenant.addingTimeInterval(-3_000))])])],
            attentes: [attente("attente-feuille", .question, "Quelle teinte pour la porte ?", "Session A",
                               depuis: maintenant.addingTimeInterval(-900))],
            renvoi: WaitPointerSnapshot(homeKey: "atelier", text: "Quelle teinte pour la porte ?", kind: .question, count: 2))
        let finie = feuille(
            mac: macPrincipal, cle: "verger", rang: 2, titre: "Verger d'essai", avancement: 1, publieLe: publie,
            maintenant: maintenant, phases: [phase(1, "Plantation", .done, 1, plans: [plan("plan-v", "Plan du verger", 3, 3)])])
        let enEchec = feuille(
            mac: macPrincipal, cle: "phare", rang: 3, titre: "Chantier du phare", avancement: 0, publieLe: publie,
            maintenant: maintenant, echec: "Spec introuvable")
        let plusRecente = FeuilleLue(
            nom: RecordNaming.feuille(mac: macPrincipal, key: "serre"), format: RoadmapSnapshot.currentFormat + 1,
            instantane: Data(#"{"format":2,"title":"Serre numérique"}"#.utf8), mac: macPrincipal, publieLe: publie)
        let illisible = FeuilleLue(
            nom: RecordNaming.feuille(mac: macPrincipal, key: "illisible"), format: RoadmapSnapshot.currentFormat,
            instantane: Data("pas du JSON".utf8), mac: macPrincipal, publieLe: publie)
        let sansFeuille = AttenteLue(
            nom: "attente-sans-feuille", feuille: "feuille-absente", titreFeuille: "Cuisine d'essai",
            question: "Faut-il garder l'ancien plan ?", depuis: maintenant.addingTimeInterval(-1_200), mac: macPrincipal)
        return [.feuille(enCours), .feuille(finie), .feuille(enEchec), .feuille(plusRecente), .feuille(illisible),
                .attente(sansFeuille)]
    }

    // MARK: - Les pièces

    private static func feuille(mac: String, cle: String, rang: Int, titre: String, avancement: Double, publieLe: Date,
                                maintenant: Date, sessions: SessionsState = .read, echec: String? = nil,
                                phases: [PhaseSnapshot] = [], attentes: [WaitSnapshot] = [],
                                renvoi: WaitPointerSnapshot? = nil) -> FeuilleLue {
        let instantane = RoadmapSnapshot(
            format: RoadmapSnapshot.currentFormat, key: cle, rank: rang, title: titre, specName: "spec-\(cle).md",
            computedAt: publieLe, failure: echec, progress: avancement, summary: "Avancement de la feuille d'essai",
            headline: nil, phases: phases, warnings: [], sessions: sessions, notices: [], waits: attentes, pointer: renvoi)
        return FeuilleLue(nom: RecordNaming.feuille(mac: mac, key: cle), format: RoadmapSnapshot.currentFormat,
                          instantane: (try? instantane.encoded()) ?? Data(), mac: mac, publieLe: publieLe)
    }

    private static func phase(_ numero: Int, _ titre: String, _ etat: PhaseState, _ avancement: Double,
                              plans: [PlanSnapshot]) -> PhaseSnapshot {
        PhaseSnapshot(number: numero, title: titre, state: etat, progress: avancement, subtitle: "", subtitleIsWarning: false,
                      plans: plans, unreadablePlans: [])
    }

    private static func plan(_ nom: String, _ titre: String, _ faites: Int, _ total: Int,
                             attentes: [WaitSnapshot] = []) -> PlanSnapshot {
        PlanSnapshot(name: nom, title: titre, copyName: nil, checked: faites, total: total, deferred: 0,
                     tasks: [TaskSnapshot(label: "Tâche d'essai", state: faites == total ? .done : .inProgress, count: nil,
                                          isNext: false, steps: [])],
                     waits: attentes)
    }

    private static func attente(_ id: String, _ genre: WaitKind, _ detail: String, _ session: String, depuis: Date) -> WaitSnapshot {
        WaitSnapshot(id: id, kind: genre, detail: detail, sessionTitle: session, since: depuis)
    }
}
