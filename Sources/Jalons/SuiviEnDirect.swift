import Foundation
import JalonsCore
import JalonsSnapshot
import Observation

/// Le suivi en direct sur le Mac : relit la demande que l'iPhone dépose dans iCloud, décide de l'état de l'Activité
/// (`Suivi`, `DecideurSuivi`) et envoie les push à APNs.
///
/// - Une évaluation à la fois : celle qui est demandée pendant une autre est refaite une fois, juste après elle.
/// - Trois déclencheurs : la relecture (60 s), une entrée de la publication qui change (après la fenêtre) et la minuterie
///   de `DecideurSuivi.prochainInstant` (attente de 2 min, 7 h 50, battement, reprise après un refus passager).
/// - Le journal ne reçoit que des comptes, des durées, des codes et des raisons d'APNs : jamais un titre, un chemin, un
///   jeton ni un JWT.
@MainActor @Observable
final class SuiviEnDirect {
    /// La ligne « Activité en direct : … » du menu ; nil quand rien n'empêche l'envoi.
    private(set) var menuLine: String?

    private struct SignatureCle: Equatable {
        var id: String
        var date: Date?
    }

    private static let prefixeMenu = "Activité en direct : "
    private static let texteRefusDefinitif = "Apple refuse l'envoi"
    /// Au-delà, des échecs de transport répétés se disent dans le menu (strict).
    private static let delaiEchec: TimeInterval = 300

    @ObservationIgnored private let lecteur: any LecteurSuivi
    @ObservationIgnored private let envoyeur: any EnvoyeurAPNs
    @ObservationIgnored private let cle: () -> Result<CleAPNs, ProblemeCle>
    @ObservationIgnored private let equipe: () -> String?
    @ObservationIgnored private let mac: String
    @ObservationIgnored private let home: String
    @ObservationIgnored private let input: @MainActor () -> PublicationInput?
    @ObservationIgnored private let journal: PublicationJournal?
    @ObservationIgnored private let relecture: Duration
    @ObservationIgnored private let fenetre: Duration
    @ObservationIgnored private let horloge: () -> Date
    @ObservationIgnored private let fuseau: TimeZone
    @ObservationIgnored private let fabriquerCorps: (EnvoiSuivi, Date) throws -> Data
    @ObservationIgnored private let dormir: @Sendable (Duration) async throws -> Void

    @ObservationIgnored private var started = false
    @ObservationIgnored private var epoch = 0
    @ObservationIgnored private var running = false
    @ObservationIgnored private var redo = false
    @ObservationIgnored private var memoire: MemoireSuivi?
    @ObservationIgnored private var jetonConnu: String?
    @ObservationIgnored private var fournisseur: JetonFournisseur?
    @ObservationIgnored private var cleCourante: SignatureCle?
    @ObservationIgnored private var cleRefusee = false
    @ObservationIgnored private var refuseeAvec: Date?
    /// Le jeton dont APNs a refusé l'envoi pour toujours : la ligne du menu dure autant que l'arrêt de ce jeton.
    @ObservationIgnored private var refusDefinitifPour: String?
    @ObservationIgnored private var transportDepuis: Date?
    @ObservationIgnored private var problemeMenu: String?
    @ObservationIgnored private var echecMenu: String?
    @ObservationIgnored private var dit: [String: String] = [:]
    @ObservationIgnored private var relectureTask: Task<Void, Never>?
    @ObservationIgnored private var minuterieTask: Task<Void, Never>?
    @ObservationIgnored private var fenetreTask: Task<Void, Never>?

    /// `fabriquerCorps` et `dormir` ne servent qu'aux tests : une charge trop grosse ne se fabrique pas avec des titres
    /// bornés, et la minuterie d'une attente de 2 min ne s'attend pas.
    init(lecteur: any LecteurSuivi, envoyeur: any EnvoyeurAPNs, cle: @escaping () -> Result<CleAPNs, ProblemeCle>,
         equipe: @escaping () -> String?, mac: String, home: String, input: @escaping @MainActor () -> PublicationInput?,
         journal: PublicationJournal?, relecture: Duration = .seconds(60), fenetre: Duration = .seconds(10),
         horloge: @escaping () -> Date = Date.init, fuseau: TimeZone = .current,
         fabriquerCorps: @escaping (EnvoiSuivi, Date) throws -> Data = { try ChargeActivite.corps($0, horodatage: $1) },
         dormir: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.lecteur = lecteur
        self.envoyeur = envoyeur
        self.cle = cle
        self.equipe = equipe
        self.mac = mac
        self.home = home
        self.input = input
        self.journal = journal
        self.relecture = relecture
        self.fenetre = fenetre
        self.horloge = horloge
        self.fuseau = fuseau
        self.fabriquerCorps = fabriquerCorps
        self.dormir = dormir
    }

    // MARK: - Cycle de vie

    func start() {
        guard !started else { return }
        started = true
        epoch += 1
        ecrire("depart relecture_s=\(Self.secondes(relecture))")
        observe()
        let mine = epoch
        let pause = relecture
        relectureTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, started, epoch == mine else { return }
                await evaluer()
                do { try await Task.sleep(for: pause) } catch { return }
            }
        }
    }

    func stop() {
        guard started else { return }
        started = false
        epoch += 1
        relectureTask?.cancel()
        relectureTask = nil
        minuterieTask?.cancel()
        minuterieTask = nil
        fenetreTask?.cancel()
        fenetreTask = nil
        ecrire("arret")
    }

    /// Lit les entrées sous suivi et se réinscrit : la lecture et l'inscription sont une seule étape, sans trou.
    private func observe() {
        guard started else { return }
        let mine = epoch
        withObservationTracking {
            _ = input()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, started, epoch == mine else { return }
                observe()
                entreeChangee()
            }
        }
    }

    private func entreeChangee() {
        guard fenetreTask == nil else { return }
        let pause = fenetre
        let mine = epoch
        fenetreTask = Task { [weak self] in
            do { try await Task.sleep(for: pause) } catch { return }
            guard let self, started, epoch == mine else { return }
            fenetreTask = nil
            await evaluer()
        }
    }

    // MARK: - Une évaluation à la fois

    /// Lit, décide et envoie une fois. Une demande d'évaluation pendant une autre la fait refaire une fois après elle.
    func evaluer() async {
        if running {
            redo = true
            return
        }
        running = true
        repeat {
            redo = false
            await evaluerUneFois()
        } while redo
        running = false
    }

    private func evaluerUneFois() async {
        let mine = epoch
        let lecture: LectureSuivi
        do {
            lecture = try await lecteur.lireSuivi()
        } catch {
            dire("demande", "injoignable", "demande etat=injoignable")
            return
        }
        guard epoch == mine else { return }
        switch lecture {
        case .absente:
            oublier()
            dire("demande", "absente", "demande etat=absente")
        case .illisible:
            oublier()
            dire("demande", "illisible", "demande etat=illisible")
        case .lue(let demande):
            guard demande.mac == mac else {
                oublier()
                dire("demande", "autre-mac", "demande etat=autre-mac")
                return
            }
            if demande.jeton != jetonConnu {
                jetonConnu = demande.jeton
                let age = Int(max(0, horloge().timeIntervalSince(demande.debut)))
                ecrire("demande etat=lue debut_s=\(age) environnement=\(demande.environnement.rawValue)")
            }
            dit["demande"] = "lue"
            await traiter(demande)
        }
    }

    /// Plus de demande pour ce Mac : la mémoire, la ligne du menu et la minuterie sont oubliées.
    private func oublier() {
        memoire = nil
        jetonConnu = nil
        transportDepuis = nil
        refusDefinitifPour = nil
        problemeMenu = nil
        echecMenu = nil
        dit["cle"] = nil
        dit["equipe"] = nil
        minuterieTask?.cancel()
        minuterieTask = nil
        majMenu()
    }

    private func traiter(_ demande: DemandeSuivi) async {
        // La clé et l'équipe, à chaque lecture : un problème qui dure, un fichier daté autrement ou une clé qui revient
        // se voient aussitôt.
        let chargee: CleAPNs
        switch cle() {
        case .failure(let probleme):
            cleCourante = nil
            fournisseur = nil
            let (mot, texte) = Self.dire(probleme)
            dire("cle", mot, "cle etat=\(mot)")
            problemeMenu = Self.prefixeMenu + texte
            majMenu()
            return
        case .success(let trouvee):
            chargee = trouvee
        }
        let signature = SignatureCle(id: chargee.idCle, date: chargee.empreinteFichier)
        if cleCourante != signature {
            cleCourante = signature
            fournisseur = nil
            envoyeur.renouvelerConnexion()
        }
        dire("cle", "ok", "cle etat=ok")
        guard let equipe = equipe() else {
            dire("equipe", "absente", "equipe etat=absente")
            problemeMenu = Self.prefixeMenu + "Jalons n'est pas signée"
            majMenu()
            return
        }
        dit["equipe"] = "ok"
        if cleRefusee {
            if refuseeAvec == chargee.empreinteFichier {
                problemeMenu = Self.prefixeMenu + "Apple refuse la clé"
                majMenu()
                return
            }
            cleRefusee = false
        }
        problemeMenu = refusDefinitifPour == demande.jeton ? Self.prefixeMenu + Self.texteRefusDefinitif : nil
        majMenu()
        let fourni = fournisseur ?? JetonFournisseur(cle: chargee, equipe: equipe)
        fournisseur = fourni

        guard let entree = input() else { return }
        let maintenant = horloge()
        let feuille = Suivi.feuille(demande.feuille, parmi: SnapshotBuilder.roadmaps(entree, home: home), mac: mac)
        let etat = Suivi.etat(feuille, plan: demande.plan, calculeLe: maintenant)
        let attente = Suivi.attenteDepuis(feuille, plan: demande.plan)
        if let envoi = DecideurSuivi.decider(demande, etat: etat, attenteDepuis: attente, memoire: memoire,
                                             maintenant: maintenant) {
            await envoyer(envoi, a: demande, fournisseur: fourni, maintenant: maintenant)
        }
        planifier(demande, etat: etat, attente: attente)
    }

    // MARK: - L'envoi

    private func envoyer(_ envoi: EnvoiSuivi, a demande: DemandeSuivi, fournisseur: JetonFournisseur,
                         maintenant: Date) async {
        let corps: Data
        do {
            corps = try fabriquerCorps(envoi, maintenant)
        } catch ChargeActivite.Erreur.tropGrosse(let octets) {
            ecrire("refus classe=taille octets=\(octets)")
            var arretee = memoire.flatMap { $0.jeton == demande.jeton ? $0 : nil } ?? MemoireSuivi(jeton: demande.jeton)
            arretee.arretee = true
            memoire = arretee
            return
        } catch {
            ecrire("refus classe=corps")
            return
        }
        let autorisation: String
        do {
            autorisation = try fournisseur.jeton(maintenant: maintenant)
        } catch {
            ecrire("refus classe=signature")
            return
        }
        let enTetes = ChargeActivite.enTetes(envoi, autorisation: autorisation)
        let depart = ContinuousClock.now
        let reponse = await envoyeur.envoyer(jeton: demande.jeton, corps: corps, enTetes: enTetes,
                                             environnement: demande.environnement)
        let duree = depart.duration(to: .now)
        let ms = Int(duree.components.seconds * 1_000 + duree.components.attoseconds / 1_000_000_000_000_000)
        let apres = horloge()
        memoire = DecideurSuivi.apres(envoi, reponse: reponse, memoire: memoire, jeton: demande.jeton, maintenant: apres)
        if case .acceptee = reponse {
            ecrire("envoi evenement=\(envoi.evenement.rawValue) raison=\(envoi.raison) priorite=\(envoi.priorite) "
                   + "statut=200 duree_ms=\(ms)")
            if envoi.evenement == .end { ecrire("fin raison=\(envoi.raison)") }
        } else {
            ecrire("refus \(reponse.texteJournal)")
        }
        switch reponse {
        case .authentification:
            fournisseur.invalider()
        case .cle:
            cleRefusee = true
            refuseeAvec = cleCourante?.date
            problemeMenu = Self.prefixeMenu + "Apple refuse la clé"
        case .definitive:
            refusDefinitifPour = demande.jeton
            problemeMenu = Self.prefixeMenu + Self.texteRefusDefinitif
        default:
            break
        }
        if case .transport = reponse {
            let depuis = transportDepuis ?? apres
            transportDepuis = depuis
            echecMenu = apres.timeIntervalSince(depuis) > Self.delaiEchec
                ? Self.prefixeMenu + "envoi en échec depuis \(Wording.heureDatee(depuis, maintenant: apres, fuseau: fuseau))" : nil
        } else {
            transportDepuis = nil
            echecMenu = nil
        }
        majMenu()
    }

    /// La minuterie : la prochaine évaluation au prochain instant que décrit `DecideurSuivi.prochainInstant`.
    private func planifier(_ demande: DemandeSuivi, etat: EtatSuivi, attente: Date?) {
        minuterieTask?.cancel()
        minuterieTask = nil
        guard started else { return }
        let maintenant = horloge()
        guard let instant = DecideurSuivi.prochainInstant(demande, etat: etat, attenteDepuis: attente, memoire: memoire,
                                                          maintenant: maintenant) else { return }
        let duree = Duration.seconds(instant.timeIntervalSince(maintenant))
        let dormir = self.dormir
        let mine = epoch
        minuterieTask = Task { [weak self] in
            do { try await dormir(duree) } catch { return }
            guard !Task.isCancelled, let self, started, epoch == mine else { return }
            minuterieTask = nil
            await evaluer()
        }
    }

    // MARK: - Journal et menu

    private func majMenu() {
        menuLine = problemeMenu ?? echecMenu
    }

    private func ecrire(_ details: String) {
        journal?.write("activite", details)
    }

    /// Écrit une ligne seulement quand l'état dit change.
    private func dire(_ cle: String, _ valeur: String, _ ligne: String) {
        guard dit[cle] != valeur else { return }
        dit[cle] = valeur
        ecrire(ligne)
    }

    private static func dire(_ probleme: ProblemeCle) -> (mot: String, texte: String) {
        switch probleme {
        case .absente: ("absente", "clé APNs absente")
        case .plusieurs: ("plusieurs", "plusieurs clés APNs, une seule attendue")
        case .droits: ("droits", "clé APNs aux droits trop ouverts (600 ou 400 attendus, sans ACL qui accorde)")
        case .illisible: ("illisible", "clé APNs illisible")
        }
    }

    private static func secondes(_ duree: Duration) -> Int {
        Int(duree.components.seconds)
    }
}
