import Foundation
import JalonsCore
import Observation

/// Les alertes du Mac : tient la règle de `DecideurAlertes` à jour d'après la présence et les attentes, et range sa
/// mémoire dans les réglages. Elle ne touche pas CloudKit : l'éditeur publie `voulue`.
///
/// - Trois déclencheurs : l'entrée du modèle qui change, la présence qui change, et une minuterie à
///   `DecideurAlertes.prochainInstant` (une attente encore jeune qui devient due, Djoko absent). `evaluer()` les rejoue
///   à la main pour les tests.
/// - La mémoire (`MemoireAlertes`) se relit au départ dans les réglages (clé `alertesMemoire`) et s'y range à chaque
///   changement : un redémarrage de Jalons ne fait ni sonner ni réannoncer.
/// - Le journal ne reçoit que la présence (`devant`, `absent`), le niveau, un compte et un nom d'enregistrement :
///   jamais un titre, une question, un nom de feuille ni une durée d'inactivité.
@MainActor @Observable
final class AlertesMac {
    /// La clé des réglages où la mémoire est rangée.
    nonisolated static let cleMemoire = "alertesMemoire"

    /// L'alerte que l'iPhone doit montrer ; nil quand aucune. L'éditeur la publie.
    private(set) var voulue: AlerteVoulue?

    @ObservationIgnored private let presence: PresenceMac
    @ObservationIgnored private let mac: String
    @ObservationIgnored private let home: String
    @ObservationIgnored private let input: @MainActor () -> PublicationInput?
    @ObservationIgnored private let reglages: UserDefaults
    @ObservationIgnored private let journal: PublicationJournal?
    @ObservationIgnored private let horloge: () -> Date
    @ObservationIgnored private let dormir: @Sendable (Duration) async throws -> Void

    @ObservationIgnored private var memoire: MemoireAlertes
    @ObservationIgnored private var presenceDite: Presence
    @ObservationIgnored private var started = false
    /// Change à chaque `start` et `stop` : une inscription d'observation ou une minuterie d'avant ne fait plus rien.
    @ObservationIgnored private var epoch = 0
    @ObservationIgnored private var minuterie: Task<Void, Never>?

    /// `dormir` ne sert qu'aux tests : la minuterie d'une attente de 2 min ne s'attend pas.
    init(presence: PresenceMac, mac: String, home: String, input: @escaping @MainActor () -> PublicationInput?,
         reglages: UserDefaults, journal: PublicationJournal?, horloge: @escaping () -> Date = Date.init,
         dormir: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.presence = presence
        self.mac = mac
        self.home = home
        self.input = input
        self.reglages = reglages
        self.journal = journal
        self.horloge = horloge
        self.dormir = dormir
        let rangee = Self.memoireRangee(dans: reglages)
        memoire = rangee
        voulue = rangee.courante
        presenceDite = presence.presence
    }

    func start() {
        guard !started else { return }
        started = true
        epoch += 1
        presence.start()
        presenceDite = presence.presence
        observer()
    }

    func stop() {
        guard started else { return }
        started = false
        epoch += 1
        minuterie?.cancel()
        minuterie = nil
        presence.stop()
    }

    /// Relit l'entrée et la présence, et décide, sans observer ni minuter à part.
    func evaluer() {
        appliquer(input(), presence.presence)
    }

    /// L'entrée de l'éditeur : celle du modèle, avec l'alerte voulue.
    static func avecAlerte(_ input: PublicationInput?, _ voulue: AlerteVoulue?) -> PublicationInput? {
        guard var input else { return nil }
        input.alerte = voulue
        return input
    }

    /// La mémoire rangée dans les réglages ; vide quand rien n'y est, ou quand ce qui y est ne se lit pas.
    nonisolated static func memoireRangee(dans reglages: UserDefaults) -> MemoireAlertes {
        guard let data = reglages.data(forKey: cleMemoire),
              let memoire = try? JSONDecoder().decode(MemoireAlertes.self, from: data) else { return MemoireAlertes() }
        return memoire
    }

    // MARK: - Observation

    /// Lit l'entrée et la présence et se réinscrit : la lecture et l'inscription sont une seule étape, sans trou.
    /// Dans `onChange`, rien ne se lit (il part avant la modification) : une tâche `@MainActor` s'en charge.
    private func observer() {
        guard started else { return }
        let mine = epoch
        var lue: PublicationInput?
        var vue = Presence.devant
        withObservationTracking {
            lue = input()
            vue = presence.presence
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, started, epoch == mine else { return }
                observer()
            }
        }
        appliquer(lue, vue)
    }

    // MARK: - La décision

    private func appliquer(_ entree: PublicationInput?, _ presenceActuelle: Presence) {
        if presenceActuelle != presenceDite {
            presenceDite = presenceActuelle
            journal?.write("alertes", "presence etat=\(presenceActuelle == .absent ? "absent" : "devant")")
        }
        guard let entree else { return }
        let maintenant = horloge()
        let attentes = SnapshotBuilder.waits(entree, home: home).map {
            AttenteVue(nom: $0.id, feuille: RecordNaming.feuille(mac: mac, key: $0.homeKey), titreFeuille: $0.homeTitle,
                       question: $0.detail, depuis: $0.since)
        }
        let avant = memoire
        let apres = DecideurAlertes.decider(attentes: attentes, presence: presenceActuelle,
                                            lectureComplete: entree.sessionsComplete, memoire: avant,
                                            maintenant: maintenant)
        if apres != avant {
            memoire = apres
            ranger()
        }
        if apres.courante != avant.courante {
            dire(apres.courante)
            voulue = apres.courante
        }
        planifier(DecideurAlertes.prochainInstant(attentes: attentes, presence: presenceActuelle, memoire: apres,
                                                  maintenant: maintenant), depuis: maintenant)
    }

    private func ranger() {
        guard let data = try? JSONEncoder().encode(memoire) else { return }
        reglages.set(data, forKey: Self.cleMemoire)
    }

    private func dire(_ courante: AlerteVoulue?) {
        guard let courante else {
            journal?.write("alertes", "aucune")
            return
        }
        journal?.write("alertes", "alerte niveau=\(courante.niveau.rawValue) nombre=\(courante.nombre)"
            + " enregistrement=\(courante.nom)")
    }

    /// Une seule minuterie : la dernière demande remplace la précédente.
    private func planifier(_ instant: Date?, depuis maintenant: Date) {
        minuterie?.cancel()
        minuterie = nil
        guard started, let instant else { return }
        let delai = max(0, instant.timeIntervalSince(maintenant))
        let mine = epoch
        minuterie = Task { [weak self, dormir] in
            do { try await dormir(.seconds(delai)) } catch { return }
            guard let self, started, epoch == mine else { return }
            evaluer()
        }
    }
}
