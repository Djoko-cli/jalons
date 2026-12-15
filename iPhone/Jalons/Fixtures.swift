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
                       "vide-premiere-lecture", "vide-compte", "vide-injoignable", "vide-rien", "titre-long", "renvoi-orphelin"]

    /// Les scénarios de l'Activité en direct (`-fixture activite-…`) : la source n'a rien publié, l'état vient de `activite`.
    static let nomsActivite = ["activite-en-cours", "activite-attend", "activite-ancien", "activite-fini", "activite-fin-attente",
                               "activite-introuvable", "activite-arrete", "activite-sans-tache", "activite-sans-lettre",
                               "activite-titre-80", "activite-attente-ancienne"]

    /// Un état inventé de l'Activité : ses attributs, son état de contenu et s'il est ancien (`isStale`).
    struct ActiviteInventee {
        var attributs: AttributsSuivi
        var etat: EtatSuivi
        var ancienne: Bool
    }

    static func activite(_ nom: String, maintenant: Date) -> ActiviteInventee? {
        guard nomsActivite.contains(nom) else { return nil }
        let instant = maintenant.timeIntervalSince1970.rounded(.down)
        let tache = "Poser les chevrons de l'atelier d'essai"
        func etat(_ etape: EtatSuivi.Etape = .enCours, phase: Int = 6, plan: String? = "a", tache rang: Int = 5, taches: Int = 9,
                  titre: String = tache, cochees: Int = 18, cases: Int = 40, il_y_a: Double = 0) -> EtatSuivi {
            EtatSuivi(etape: etape, phase: phase, plan: plan, tache: rang, taches: taches, titreTache: titre, cochees: cochees,
                      cases: cases, calculeLe: instant - il_y_a)
        }
        var ancienne = false
        let contenu: EtatSuivi
        switch nom {
        case "activite-attend", "activite-fin-attente": contenu = etat(.attend)
        case "activite-ancien": contenu = etat(il_y_a: 3_900); ancienne = true
        // G6, M1 : une attente ancienne (le Mac muet depuis plus d'une heure) : le triangle de la compacte, la main de la dépliée.
        case "activite-attente-ancienne": contenu = etat(.attend, il_y_a: 3_900); ancienne = true
        case "activite-fini": contenu = etat(.fini, tache: 9, titre: "", cochees: 40)
        case "activite-introuvable": contenu = etat(.introuvable, phase: 0, plan: nil, tache: 0, taches: 0, titre: "", cochees: 0, cases: 0)
        case "activite-arrete": contenu = etat(.arrete)
        case "activite-sans-tache": contenu = etat(tache: 0, taches: 0, titre: "", cochees: 12)
        case "activite-sans-lettre": contenu = etat(phase: 1, plan: nil, tache: 2, taches: 5, cochees: 6, cases: 20)
        case "activite-titre-80": contenu = etat(titre: Suivi.titre(String(repeating: "Poser les chevrons de l'atelier d'essai. ", count: 4)))
        default: contenu = etat()
        }
        return ActiviteInventee(
            attributs: AttributsSuivi(titreFeuille: "Atelier fictif", feuille: "feuille-fixture", plan: "2026-12-08-phase-6a-essai.md",
                                      mac: macPrincipal, debut: maintenant.addingTimeInterval(-600)),
            etat: contenu, ancienne: ancienne)
    }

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
        if nomsActivite.contains(nom) { return page([]) }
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
        case "titre-long":
            return page(titreLong(maintenant))
        case "renvoi-orphelin":
            // m21 : une feuille dont le renvoi mène à une frise qui n'existe pas : la ligne reste, en texte seul.
            return page([.feuille(feuille(mac: macPrincipal, cle: "atelier", rang: 1, titre: "Atelier fictif", avancement: 0.5,
                                          publieLe: maintenant.addingTimeInterval(-300), maintenant: maintenant,
                                          renvoi: WaitPointerSnapshot(homeKey: "disparue", text: "2 attentes du dépôt sur la frise « Disparue d'essai »",
                                                                      kind: .question, count: 2)))])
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

    /// Cinq feuilles (finie ; en cours avec attentes de plan, de feuille et renvoi, sessions illisibles, et deux phases en
    /// cours : la courante et une phase entamée après elle ; en échec ; format plus récent ; illisible), et une attente
    /// sans feuille.
    private static func complet(_ maintenant: Date) -> [EnregistrementZone] {
        let publie = maintenant.addingTimeInterval(-300)
        let enCours = feuille(
            mac: macPrincipal, cle: "atelier", rang: 1, titre: "Atelier fictif", avancement: 0.4375, publieLe: publie,
            maintenant: maintenant, sessions: .incomplete, avertissements: ["Plan sans case à cocher : plan-vide.md"],
            phases: [phase(1, "Fondations", .done, 1, sousTitre: "4 tâches sur 4", plans: [plan("plan-1", "Premier plan", 4, 4)]),
                     phase(2, "Charpente, fermes et contreventement de l'atelier d'essai", .current, 0.5, sousTitre: "2 tâches sur 4", illisibles: ["plan-casse.md"],
                           plans: [planDetaille(attentes: [attente("attente-plan", .review, "Relire la charpente", "Session B",
                                                                   depuis: maintenant.addingTimeInterval(-3_000))]),
                                   plan("plan-annexe", "Plan annexe", 0, 2)]),
                     // Entamée avant la fin de la phase 2 : le Mac la publie `current`, comme la courante.
                     phase(3, "Couverture", .current, 0.25, sousTitre: "25\u{202F}%",
                           plans: [plan("plan-3", "Plan de couverture", 1, 4,
                                        attentes: [attente("attente-couverture", .question, "Quelle couleur pour les tuiles ?",
                                                           "Session C", depuis: maintenant.addingTimeInterval(-90_000))])]),
                     phase(4, "Finitions", .upcoming, 0, sousTitre: "Plan à écrire", plans: [])],
            attentes: [attente("attente-feuille", .question, "Quelle teinte pour la porte ?", "Session A",
                               depuis: maintenant.addingTimeInterval(-900))],
            renvoi: WaitPointerSnapshot(homeKey: "verger", text: "2 attentes du dépôt sur la frise « Verger d'essai »",
                                        kind: .question, count: 2))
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
            nom: "attente-sans-feuille", feuille: "feuille-absente", titreFeuille: "Réfection de la toiture du grand hangar d'essai",
            question: "Faut-il garder l'ancien plan ?", depuis: maintenant.addingTimeInterval(-1_200), mac: macPrincipal)
        // Le Mac écrit un enregistrement `Attente` par attente de l'instantané (feuille, plans, `Presentation.waitDetail`) :
        // les widgets comptent ces enregistrements, pas les attentes des instantanés.
        let nomEnCours = RecordNaming.feuille(mac: macPrincipal, key: "atelier")
        let publiees = [attente("attente-feuille", .question, "Quelle teinte pour la porte ?", "Session A", depuis: maintenant.addingTimeInterval(-900)),
                        attente("attente-plan", .review, "Relire la charpente", "Session B", depuis: maintenant.addingTimeInterval(-3_000)),
                        attente("attente-couverture", .question, "Quelle couleur pour les tuiles ?", "Session C", depuis: maintenant.addingTimeInterval(-90_000))]
            .map { enregistrement -> EnregistrementZone in
                .attente(AttenteLue(nom: enregistrement.id, feuille: nomEnCours, titreFeuille: "Atelier fictif",
                                    question: enregistrement.detail, depuis: enregistrement.since, mac: macPrincipal))
            }
        return [.feuille(enCours), .feuille(finie), .feuille(enEchec), .feuille(plusRecente), .feuille(illisible),
                .attente(sansFeuille)] + publiees
    }

    // MARK: - titre-long

    /// Une feuille au titre long (37 caractères, comme le premier titre d'une vraie spec), aux sessions illisibles et à trois
    /// attentes de feuille : le rectangulaire et la ligne des attentes y sont au plus étroit (le résumé du Mac, la main et le
    /// triangle doivent y tenir). Les règles du producteur : trois phases, la deuxième en cours à 50 %, résumé « Phase 2 · 50 % ».
    private static func titreLong(_ maintenant: Date) -> [EnregistrementZone] {
        let titre = "Chantier de la grande serre du verger"
        let attentes = (1...3).map { attente("attente-\($0)", .question, "Question \($0) ?", "Session \($0)",
                                              depuis: maintenant.addingTimeInterval(-Double($0) * 600)) }
        let longue = feuille(mac: macPrincipal, cle: "serre-longue", rang: 1, titre: titre, avancement: 0.5,
                             publieLe: maintenant.addingTimeInterval(-300), maintenant: maintenant, sessions: .incomplete,
                             attentes: attentes)
        let nom = RecordNaming.feuille(mac: macPrincipal, key: "serre-longue")
        return [.feuille(longue)] + attentes.map { enregistrement -> EnregistrementZone in
            .attente(AttenteLue(nom: enregistrement.id, feuille: nom, titreFeuille: titre, question: enregistrement.detail,
                                depuis: enregistrement.since, mac: macPrincipal))
        }
    }

    // MARK: - Les pièces

    private static func feuille(mac: String, cle: String, rang: Int, titre: String, avancement: Double, publieLe: Date,
                                maintenant: Date, sessions: SessionsState = .read, echec: String? = nil,
                                avertissements: [String] = [], phases: [PhaseSnapshot] = [], attentes: [WaitSnapshot] = [],
                                renvoi: WaitPointerSnapshot? = nil) -> FeuilleLue {
        // Les règles du producteur (`SnapshotBuilder`) : une feuille en échec n'a ni phase ni avancement ; une feuille lue a des
        // phases, dont au moins une « en cours » tant qu'elle n'est pas finie (la courante, et toute phase entamée après
        // elle), et un résumé « Phase N · P % » ou « terminée ».
        let phases = echec == nil && phases.isEmpty ? phasesPour(avancement: avancement) : phases
        let instantane = RoadmapSnapshot(
            format: RoadmapSnapshot.currentFormat, key: cle, rank: rang, title: titre, specName: "spec-\(cle).md",
            computedAt: publieLe, failure: echec, progress: echec == nil ? avancement : 0, summary: resume(phases: phases, echec: echec),
            headline: phases.isEmpty ? nil : headline(phases), phases: phases, warnings: avertissements, sessions: sessions, notices: [], waits: attentes, pointer: renvoi)
        return FeuilleLue(nom: RecordNaming.feuille(mac: mac, key: cle), format: RoadmapSnapshot.currentFormat,
                          instantane: (try? instantane.encoded()) ?? Data(), mac: mac, publieLe: publieLe)
    }

    /// Le résumé du Mac (`Presentation.roadmapSummary`) : « Phase 2 · 50 % » pour la première phase non finie, « terminée »
    /// quand toutes le sont, « illisible » pour une feuille en échec.
    private static func resume(phases: [PhaseSnapshot], echec: String?) -> String {
        if echec != nil { return "illisible" }
        guard let courante = phases.first(where: { $0.state != .done }) else { return "terminée" }
        return "Phase \(courante.number) · \(Wording.percent(courante.progress))"
    }

    /// Trois phases de quatre étapes dont la part faite vaut `avancement` : les phases finies d'abord, une « en cours »
    /// tant que l'avancement n'est pas total, les autres « à venir ».
    private static func phasesPour(avancement: Double) -> [PhaseSnapshot] {
        let faites = Int((avancement * 12).rounded())
        return (1...3).map { numero in
            let dansLaPhase = min(max(faites - (numero - 1) * 4, 0), 4)
            let etat: PhaseState = dansLaPhase == 4 ? .done : (faites >= (numero - 1) * 4 && faites < numero * 4 ? .current : .upcoming)
            return phase(numero, "Phase d'essai \(numero)", etat, Double(dansLaPhase) / 4,
                         plans: [plan("plan-g\(numero)", "Plan d'essai \(numero)", dansLaPhase, 4)])
        }
    }

    private static func headline(_ phases: [PhaseSnapshot]) -> String {
        let faites = phases.filter { $0.state == .done }.count
        return faites == phases.count ? "Toutes les phases sont terminées" : Wording.phasesDone(faites, of: phases.count)
    }

    private static func phase(_ numero: Int, _ titre: String, _ etat: PhaseState, _ avancement: Double, sousTitre: String = "",
                              illisibles: [String] = [], plans: [PlanSnapshot]) -> PhaseSnapshot {
        PhaseSnapshot(number: numero, title: titre, state: etat, progress: avancement, subtitle: sousTitre,
                      subtitleIsWarning: false, plans: plans, unreadablePlans: illisibles)
    }

    /// Un plan lu dans une copie de travail, aux tâches de tous les états et aux étapes de tous les états.
    private static func planDetaille(attentes: [WaitSnapshot]) -> PlanSnapshot {
        func tache(_ libelle: String, _ etat: TaskState, suivante: Bool = false, compte: String? = nil,
                   etapes: [StepSnapshot] = []) -> TaskSnapshot {
            TaskSnapshot(label: libelle, state: etat, count: compte, isNext: suivante, steps: etapes)
        }
        return PlanSnapshot(
            // Les totaux accordés aux tâches, comme dans un vrai instantané : 2/2, 2/7 et 2 reportées, 0/3, et la tâche
            // reportée (une case).
            name: "plan-2", title: "Second plan", copyName: "copie-essai", checked: 4, total: 12, deferred: 3,
            tasks: [tache("Poser les poutres maîtresses et les chevrons de l'atelier d'essai", .done, compte: "2/2"),
                    // Les bancs (phase 2) : une étape avec vous à passages, dépliés d'office (elle est l'étape suivante),
                    // une étape sans marque à passages, repliés (« 0/2 » gris), et une tâche à passages repliés.
                    tache("Monter les fermes", .inProgress, suivante: true, compte: "2/7 · 2 reportées", etapes: [
                        StepSnapshot(label: "Tracer les gabarits", state: .done),
                        StepSnapshot(label: "Assembler la ferme d'essai (Djoko)", state: .next, withYou: true),
                        StepSnapshot(label: "Passage 1 : ferme de rive", state: .done, passageOf: 1),
                        StepSnapshot(label: "Passage 2 : ferme centrale", state: .todo, passageOf: 1),
                        StepSnapshot(label: "Passage 3 : reprise", state: .deferred, passageOf: 1),
                        StepSnapshot(label: "Couper les pièces", state: .todo),
                        StepSnapshot(label: "Passage 1 : montants", state: .todo, passageOf: 5),
                        StepSnapshot(label: "Passage 2 : traverses", state: .todo, passageOf: 5),
                        StepSnapshot(label: "Vernir plus tard", state: .deferred)]),
                    tache("Poser le faîtage", .todo, compte: "0/3", etapes: [
                        StepSnapshot(label: "Fixer la poutre faîtière (Djoko)", state: .todo, withYou: true),
                        StepSnapshot(label: "Passage 1 : poutre d'essai", state: .todo, passageOf: 0),
                        StepSnapshot(label: "Passage 2 : poutre finale", state: .todo, passageOf: 0)]),
                    tache("Traiter le bois", .deferred)],
            waits: attentes)
    }

    private static func plan(_ nom: String, _ titre: String, _ faites: Int, _ total: Int,
                             attentes: [WaitSnapshot] = []) -> PlanSnapshot {
        PlanSnapshot(name: nom, title: titre, copyName: nil, checked: faites, total: total, deferred: 0,
                     // Les étapes accordées au compte, comme dans un vrai instantané (toutes les étapes y sont) : la part
                     // du camembert en vient. Sans étape faite, la tâche est « à faire », comme le dit la règle du Mac.
                     tasks: [TaskSnapshot(label: "Tâche d'essai",
                                          state: faites == total ? .done : faites == 0 ? .todo : .inProgress, count: nil,
                                          isNext: false,
                                          steps: (0..<total).map { StepSnapshot(label: "Étape d'essai \($0 + 1)",
                                                                                state: $0 < faites ? .done : .todo) })],
                     waits: attentes)
    }

    private static func attente(_ id: String, _ genre: WaitKind, _ detail: String, _ session: String, depuis: Date) -> WaitSnapshot {
        WaitSnapshot(id: id, kind: genre, detail: detail, sessionTitle: session, since: depuis)
    }
}
