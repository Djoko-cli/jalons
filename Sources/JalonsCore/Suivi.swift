import Foundation
import JalonsSnapshot

/// Le suivi d'un plan par l'Activité en direct : constantes et fonctions pures, communes au Mac et à l'iPhone.
public enum Suivi {
    /// 7 h 50 : le Mac termine l'Activité avant la limite d'iOS.
    public static let dureeMaximale: TimeInterval = 28_200
    /// 8 h : la limite d'iOS pour une Activité.
    public static let limiteIOS: TimeInterval = 28_800
    /// Une attente met fin au suivi au bout de 2 minutes, comptées depuis le plus tardif de sa naissance et du début du suivi.
    public static let attenteMaximale: TimeInterval = 120
    /// Une Activité qui n'a rien reçu depuis une heure se dit ancienne.
    public static let peremption: TimeInterval = 3_600
    /// Une fin reste 15 minutes sur l'écran.
    public static let retrait: TimeInterval = 900
    /// Un état inchangé se renvoie toutes les 20 minutes.
    public static let battement: TimeInterval = 1_200
    public static let longueurTitre = 80
    public static let octetsTitre = 240

    /// « 6a » pour `…-phase-6a-…` : le numéro de phase lu comme `PlanLocator.phaseNumber(inFileName:)` (mot isolé, zéros de
    /// tête ignorés), puis une seule lettre minuscule suivie d'une non-lettre ou de la fin du nom. Sans lettre, ou avec
    /// plusieurs (`6activite`, `2bis`) ou une majuscule (`6A`) : nil.
    public static func libellePlan(_ nomFichier: String) -> String? {
        guard PlanLocator.phaseNumber(inFileName: nomFichier) != nil,
              let match = nomFichier.firstMatch(of: #/(?i)(?:^|[^a-z])phase[-_ ]?0*(\d+)(.*)$/#),
              let lettre = match.2.first, ("a"..."z").contains(lettre),
              !(match.2.dropFirst().first?.isLetter ?? false) else { return nil }
        return "\(match.1)\(lettre)"
    }

    /// L'état de l'Activité d'un plan, calculé sur l'instantané publié (sur le Mac comme sur l'iPhone) : introuvable si
    /// l'instantané manque, est en échec ou ne contient pas le plan ; sinon `attend` (attentes du plan seulement),
    /// `fini`, `enCours`. Une lecture incomplète des fiches ne change rien : la frise dit l'inconnu.
    public static func etat(_ instantane: RoadmapSnapshot?, plan nom: String, calculeLe: Date) -> EtatSuivi {
        let instant = calculeLe.timeIntervalSince1970
        guard let (phase, plan) = trouve(instantane, plan: nom) else {
            return EtatSuivi(etape: .introuvable, phase: 0, plan: nil, tache: 0, taches: 0, titreTache: "", cochees: 0,
                             cases: 0, calculeLe: instant)
        }
        let courante = plan.tasks.firstIndex { $0.state != .done && $0.state != .deferred }
        let taches = plan.tasks.count
        let titreTache = courante.map { index -> String in
            let label = plan.tasks[index].label.replacing(#/^Tâche \d+(?: : )?/#, with: "")
            return titre(Wording.plainText(label))
        } ?? ""
        let etape: EtatSuivi.Etape = !plan.waits.isEmpty ? .attend
            : (plan.checked == plan.total && plan.total + plan.deferred > 0) ? .fini : .enCours
        let rang = taches == 0 ? 0 : (etape == .fini ? taches : (courante.map { $0 + 1 } ?? taches))
        return EtatSuivi(etape: etape, phase: phase, plan: lettre(de: nom), tache: rang, taches: taches,
                         titreTache: titreTache, cochees: plan.checked, cases: plan.total, calculeLe: instant)
    }

    /// Le `since` le plus ancien des attentes du plan (celles du plan seulement, jamais celles de la feuille).
    public static func attenteDepuis(_ instantane: RoadmapSnapshot?, plan nom: String) -> Date? {
        trouve(instantane, plan: nom)?.1.waits.map(\.since).min()
    }

    /// « Phase 6 · plan 6a · tâche 5 sur 9 », « Phase 6 · tâche 5 sur 9 » sans lettre de plan,
    /// « Phase 6 · plan 6a · 12 cases sur 40 » sans tâche.
    public static func ligne(_ etat: EtatSuivi) -> String {
        var parties = ["Phase \(etat.phase)"]
        if let plan = etat.plan { parties.append("plan \(etat.phase)\(plan)") }
        parties.append(etat.taches > 0 ? "tâche \(etat.tache) sur \(etat.taches)" : "\(etat.cochees) \(etat.cochees <= 1 ? "case" : "cases") sur \(etat.cases)")
        return parties.joined(separator: " · ")
    }

    /// Le titre d'une tâche coupé à 80 caractères et 240 octets UTF-8, sur une limite de graphème ; une coupe finit par
    /// « … », comprise dans la borne.
    public static func titre(_ texte: String) -> String {
        if texte.count <= longueurTitre && texte.utf8.count <= octetsTitre { return texte }
        let points = "…"
        var coupe = ""
        var caracteres = 0
        var octets = 0
        for caractere in texte {
            let taille = String(caractere).utf8.count
            guard caracteres + 1 + 1 <= longueurTitre, octets + taille + points.utf8.count <= octetsTitre else { break }
            coupe.append(caractere)
            caracteres += 1
            octets += taille
        }
        while coupe.last?.isWhitespace == true { coupe.removeLast() }
        return coupe + points
    }

    /// La feuille dont le nom d'enregistrement est `nom`, parmi celles d'un Mac.
    public static func feuille(_ nom: String, parmi: [RoadmapSnapshot], mac: String) -> RoadmapSnapshot? {
        parmi.first { RecordNaming.feuille(mac: mac, key: $0.key) == nom }
    }

    private static func lettre(de nomFichier: String) -> String? {
        libellePlan(nomFichier).map { String($0.drop { $0.isNumber }) }
    }

    private static func trouve(_ instantane: RoadmapSnapshot?, plan nom: String) -> (Int, PlanSnapshot)? {
        guard let instantane, instantane.failure == nil else { return nil }
        for phase in instantane.phases {
            if let plan = phase.plans.first(where: { $0.name == nom }) { return (phase.number, plan) }
        }
        return nil
    }
}
