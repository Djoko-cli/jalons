import Foundation
import JalonsCore
import JalonsSnapshot

/// Une attente affichée : l'en-tête (« Vous attend depuis 3 j ») et le détail de l'instantané.
public struct AttenteAffichee: Sendable, Equatable, Identifiable {
    public var id: String
    public var type: WaitKind
    public var enTete: String
    public var detail: String
    /// Le titre de la session, au-dessus de la question ; nil pour une relecture (son détail l'est déjà) ou sans titre.
    public var session: String? = nil
}

/// Le renvoi vers la feuille du dépôt qui porte les attentes : `nomCible` est un nom d'enregistrement, jamais une clé.
public struct Renvoi: Sendable, Equatable {
    public var texte: String
    public var type: WaitKind
    public var nomCible: String
    /// Faux quand la frise cible ne s'ouvre pas : la ligne reste, en texte seul.
    public var ouvrable: Bool = true
}

/// Une étape de la frise. Les champs des bancs (phase 2) gardent leur défaut pour une étape sans marque ni passage : un
/// instantané qui les précède donne les étapes à plat, comme avant.
public struct EtapeAffichee: Sendable, Equatable {
    public var libelle: String
    public var etat: StepState
    /// L'étape d'un groupe avec vous : la silhouette rose en fin de ligne, jamais sur un passage.
    public var avecVous: Bool = false
    /// Ses passages, en retrait sous elle.
    public var passages: [EtapeAffichee] = []
    /// « 1/2 » : passages faits sur passages non reportés ; nil quand aucun n'est compté (le chevron reste).
    public var comptePassages: String? = nil
    /// Ce que VoiceOver dit du compte : « 1 passage fait sur 2 ».
    public var comptePassagesDit: String? = nil
    /// Les passages se montrent d'office : l'étape suivante de la tâche suivante est dans le groupe.
    public var passagesDeplies: Bool = false
    /// La clé du dépli manuel de ses passages : la clé de la tâche et le rang de l'étape ; vide sans passage.
    public var clePassages: String = ""
}

public struct TacheAffichee: Sendable, Equatable {
    public var libelle: String
    public var etat: TaskState
    public var compte: String?
    public var estSuivante: Bool
    public var etapes: [EtapeAffichee]
    public var depliee: Bool
    /// Ce qui retrouve cette tâche d'une lecture à l'autre (son dépliage manuel).
    public var cle: String
    /// La part de son camembert quand elle est en cours : `TaskSnapshot.progress`, la règle du Mac.
    public var part: Double
    /// « encore N étapes avec vous » sous son titre : ses étapes avec vous ni faites ni reportées.
    public var resteAvecVous: Int = 0
}

public struct PlanAffiche: Sendable, Equatable {
    /// Le nom du fichier du plan : l'identifiant du suivi.
    public var nom: String
    /// Vrai tant que toutes ses cases ne sont pas cochées.
    public var suivable: Bool
    public var titre: String
    public var copie: String?
    public var aideCopie: String?
    public var montreTitre: Bool
    public var attentes: [AttenteAffichee]
    public var taches: [TacheAffichee]
}

public struct PhaseAffichee: Sendable, Equatable, Identifiable {
    /// Le numéro de la phase.
    public var id: Int
    public var titre: String
    public var etat: PhaseState
    public var avancement: Double
    public var sousTitre: String
    public var sousTitreAvertit: Bool
    public var depliee: Bool
    public var typesAttente: [WaitKind]
    public var sessionsQuiAttendent: String?
    public var plans: [PlanAffiche]
    public var plansIllisibles: [String]
    /// « encore N étapes avec vous » sur la ligne de la phase : rien pour une phase cochée, cases hors tâche comprises.
    public var resteAvecVous: Int = 0
}

/// Un plan que l'Activité peut suivre.
public struct PlanSuivable: Sendable, Equatable, Identifiable {
    public var id: String { nom }
    public var nom: String
    public var libelle: String
    public var phase: Int
}

public struct Frise: Sendable, Equatable {
    public var titre: String
    public var avancement: Double
    public var finie: Bool
    public var resume: String
    public var lignePhases: String?
    public var attentes: [AttenteAffichee]
    public var renvoi: Renvoi?
    public var echec: String?
    public var phases: [PhaseAffichee]
    public var avis: [String]
    public var avertissements: [String]
    public var pied: Pied

    /// Les plans à suivre en direct.
    public var plansSuivables: [PlanSuivable] {
        phases.flatMap { phase in
            phase.plans.filter(\.suivable).map { plan in
                let libelle = Suivi.libellePlan(plan.nom).map { "Plan \($0) — \(plan.titre)" } ?? "Phase \(phase.id) — \(plan.titre)"
                return PlanSuivable(nom: plan.nom, libelle: libelle, phase: phase.id)
            }
        }
    }
}

extension Lecture {
    /// La frise d'une feuille, avec les textes et les règles de dépliage de la frise du Mac.
    public static func frise(_ instantane: RoadmapSnapshot, mac: String, publieLe: Date, lien: Lien, maintenant: Date,
                             fuseau: TimeZone = .current) -> Frise {
        let echec = instantane.failure
        // Une feuille en échec n'a pas de phase : son texte, ses attentes, son renvoi et ses avis.
        let phases = echec == nil ? instantane.phases.map { phase($0, maintenant: maintenant) } : []
        let finie = echec == nil && !instantane.phases.isEmpty && instantane.phases.allSatisfy { $0.state == .done }
        // Une lecture incomplète des fiches se dit toujours : jamais l'absence d'attente à sa place.
        var avis = instantane.notices
        if instantane.sessions == .incomplete && avis.isEmpty { avis = ["État des sessions illisible"] }
        let avertissements = instantane.warnings.isEmpty ? []
            : ["Lecture incomplète : l'avancement peut être faux"] + instantane.warnings
        return Frise(
            titre: instantane.title, avancement: instantane.progress, finie: finie, resume: instantane.summary,
            lignePhases: instantane.headline, attentes: instantane.waits.map { attente($0, maintenant: maintenant) },
            renvoi: instantane.pointer.map {
                // Dans le Mac de la feuille : deux Mac qui suivent le même dépôt publient la même clé.
                Renvoi(texte: $0.text, type: $0.kind, nomCible: RecordNaming.feuille(mac: mac, key: $0.homeKey))
            },
            echec: echec, phases: phases, avis: avis, avertissements: avertissements,
            pied: pied(publieLe: publieLe, lien: lien, maintenant: maintenant, fuseau: fuseau))
    }

    private static func attente(_ attente: WaitSnapshot, maintenant: Date) -> AttenteAffichee {
        AttenteAffichee(id: attente.id, type: attente.kind,
                        enTete: Presentation.waitHeadline(kind: attente.kind, since: attente.since, now: maintenant),
                        detail: attente.detail,
                        session: Presentation.waitSessionLine(isReview: attente.kind == .review,
                                                              sessionTitle: attente.sessionTitle))
    }

    /// La clé de dépliage de chaque tâche d'un plan : le nom du plan, le libellé et le rang parmi les libellés identiques.
    /// Elle ne change pas quand un plan apparaît ou disparaît avant celui-ci (la clé du Mac suit le fichier et le numéro).
    private static func cles(_ plan: PlanSnapshot) -> [String] {
        var vus: [String: Int] = [:]
        return plan.tasks.map { tache in
            let rang = vus[tache.label, default: 0]
            vus[tache.label] = rang + 1
            return "\(plan.name)#\(tache.label)#\(rang)"
        }
    }

    private static func phase(_ phase: PhaseSnapshot, maintenant: Date) -> PhaseAffichee {
        let attentes = phase.plans.flatMap(\.waits)
        let plans = phase.plans.map { plan -> PlanAffiche in
            PlanAffiche(
                nom: plan.name, suivable: plan.checked < plan.total, titre: plan.title, copie: plan.copyName, aideCopie: plan.copyName.map(Wording.copyHelp),
                // Comme sur le Mac : un plan sans tâche ne montre son titre que s'il attend (sans quoi son attente n'aurait
                // pas d'auteur), jamais autrement ; un plan à tâches le montre quand la phase en a plusieurs ou qu'il vient
                // d'une copie.
                montreTitre: plan.tasks.isEmpty ? !plan.waits.isEmpty : (phase.plans.count > 1 || plan.copyName != nil),
                attentes: plan.waits.map { attente($0, maintenant: maintenant) },
                taches: cles(plan).enumerated().map { index, cle in
                    let tache = plan.tasks[index]
                    return TacheAffichee(libelle: tache.label, etat: tache.state, compte: tache.count, estSuivante: tache.isNext,
                                  etapes: etapes(tache, cle: cle),
                                  depliee: !tache.steps.isEmpty && tache.isNext, cle: cle,
                                  part: tache.progress, resteAvecVous: tache.resteAvecVous)
                })
        }
        return PhaseAffichee(
            id: phase.number, titre: phase.title, etat: phase.state, avancement: phase.progress, sousTitre: phase.subtitle,
            sousTitreAvertit: phase.subtitleIsWarning, depliee: phase.state == .current || !attentes.isEmpty,
            typesAttente: attentes.map(\.kind), sessionsQuiAttendent: Wording.waitingSessions(attentes.count), plans: plans,
            plansIllisibles: phase.unreadablePlans.map { "Plan illisible : \($0)" }, resteAvecVous: phase.resteAvecVous)
    }

    /// Les étapes d'une tâche, une par groupe, ses passages rangés dedans, par les règles relues dans l'instantané
    /// (`TaskSnapshot.groupes` et ses jumelles, parité avec le Mac). Un passage qui porte le glyphe « étape suivante »
    /// prend l'état `.next`. Sans passage, les champs des passages gardent leur défaut : l'étape s'affiche comme avant.
    private static func etapes(_ tache: TaskSnapshot, cle: String) -> [EtapeAffichee] {
        tache.groupes.enumerated().compactMap { rang, groupe in
            guard tache.steps.indices.contains(groupe.etape) else { return nil }
            let etape = tache.steps[groupe.etape]
            let suivant = tache.passageSuivant(groupe)
            let passages = groupe.passages.compactMap { r -> EtapeAffichee? in
                guard tache.steps.indices.contains(r) else { return nil }
                return EtapeAffichee(libelle: tache.steps[r].label, etat: r == suivant ? .next : tache.steps[r].state)
            }
            let compte = tache.comptePassages(groupe)
            let estCompte = compte.comptes > 0
            return EtapeAffichee(
                libelle: etape.label, etat: etape.state, avecVous: etape.withYou == true, passages: passages,
                comptePassages: estCompte ? Wording.passageCount(checked: compte.faits, total: compte.comptes) : nil,
                comptePassagesDit: estCompte ? Wording.passageCountSpoken(checked: compte.faits, total: compte.comptes) : nil,
                passagesDeplies: !passages.isEmpty && tache.passagesDepliesParDefaut(groupe),
                clePassages: passages.isEmpty ? "" : Presentation.passagesKey(taskKey: cle, rank: rang))
        }
    }
}
