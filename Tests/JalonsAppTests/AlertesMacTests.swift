import Foundation
import JalonsCore
import Observation
import Testing
@testable import Jalons

// La présence et les alertes du Mac, avec des lectures du système factices, une horloge réglée à la main, des réglages
// jetables et un journal temporaire. Chemins, titres et questions sont inventés ; aucun test ne touche CloudKit.

private let home = "/maison-fictive/anna"
private let monMac = "mac-0000000000000001"
private let t0 = Date(timeIntervalSince1970: 1_700_000_000)
private let titreMarque = "Titre-ESSAI-7f3a"
private let questionMarque = "Question-ESSAI-91c2"
private let nomVerrouillee = Notification.Name("com.apple.screenIsLocked")
private let nomDeverrouillee = Notification.Name("com.apple.screenIsUnlocked")

/// Les entrées du modèle passent par un objet observable, pour que l'observation marche.
@MainActor @Observable
private final class Source {
    var input: PublicationInput?
}

/// Ce que le système dirait, et l'heure : réglés à la main depuis le test, lus depuis n'importe quel fil.
private final class Reel: @unchecked Sendable {
    private let verrou = NSLock()
    private var secondes: TimeInterval = 400
    private var fermee = false
    private var maintenantCourant = t0

    var inactivite: TimeInterval {
        get { verrou.withLock { secondes } }
        set { verrou.withLock { secondes = newValue } }
    }

    var verrouillee: Bool {
        get { verrou.withLock { fermee } }
        set { verrou.withLock { fermee = newValue } }
    }

    var maintenant: Date {
        get { verrou.withLock { maintenantCourant } }
        set { verrou.withLock { maintenantCourant = newValue } }
    }
}

/// Les durées demandées à la minuterie, dans l'ordre.
private final class Demandes: @unchecked Sendable {
    private let verrou = NSLock()
    private var durees: [Duration] = []

    func ajouter(_ duree: Duration) -> Int { verrou.withLock { durees.append(duree); return durees.count } }
    var toutes: [Duration] { verrou.withLock { durees } }
}

private func fiche(_ stem: String) -> PublicationSource {
    PublicationSource(path: "\(home)/Dev/depot-\(stem)/\(stem).md", state: .failed(.noSpecChosen),
                      place: WaitPlace(repository: "/depot-fictif-\(stem)", copyRoots: ["/depot-fictif-\(stem)"],
                                       plansByCopy: [:]),
                      watchUnavailable: false)
}

private func question(_ text: String = "Une question ?", session: String = "session-1", depuis: Date = t0) -> Wait {
    Wait(sessionID: session, sessionTitle: "Session fictive", kind: .question(text), since: depuis, plan: nil,
         turn: "tour-1")
}

private func entree(_ stem: String = "a", waits: [Wait] = [], complete: Bool = true) -> PublicationInput {
    let source = fiche(stem)
    return PublicationInput(sources: [source], layout: WaitBoard.Layout(waits: waits.isEmpty ? [:] : [source.path: waits],
                                                                        pointers: [:]),
                            sessionsNotices: [], sessionsComplete: complete, now: t0)
}

@MainActor
private func eventually(_ timeout: Duration = .seconds(3), _ condition: @MainActor () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return condition()
}

/// Le banc d'un test : présence, entrées, réglages et journal à lui.
@MainActor
private final class Banc {
    let source = Source()
    let reel = Reel()
    let centre = NotificationCenter()
    let suite = "jalons-alertes-\(UUID().uuidString)"
    let reglages: UserDefaults
    let dossier: URL
    let journalURL: URL
    let journal: PublicationJournal
    private(set) var presences: [PresenceMac] = []
    private(set) var alertes: [AlertesMac] = []

    init(inactivite: TimeInterval = 400) {
        reglages = UserDefaults(suiteName: suite)!
        dossier = FileManager.default.temporaryDirectory
            .appendingPathComponent("jalons-alertes-\(UUID().uuidString)", isDirectory: true)
        journalURL = dossier.appendingPathComponent("publication.log")
        journal = PublicationJournal(url: journalURL)
        reel.inactivite = inactivite
    }

    func presence(intervalle: Duration = .seconds(3600)) -> PresenceMac {
        let reel = self.reel
        let presence = PresenceMac(inactivite: { reel.inactivite }, verrouillee: { reel.verrouillee },
                                   notifications: centre, horloge: { reel.maintenant }, intervalle: intervalle)
        presences.append(presence)
        return presence
    }

    func creer(presence: PresenceMac? = nil,
               dormir: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) })
        -> AlertesMac {
        let reel = self.reel
        let source = self.source
        let alertes = AlertesMac(presence: presence ?? self.presence(), mac: monMac, home: home,
                                 input: { source.input }, reglages: reglages, journal: journal,
                                 horloge: { reel.maintenant }, dormir: dormir)
        self.alertes.append(alertes)
        return alertes
    }

    func lignes() -> [String] {
        ((try? String(contentsOf: journalURL, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    /// Les détails des lignes `alertes`, sans l'horodatage.
    func details() -> [String] {
        lignes().compactMap { ligne in
            let parts = ligne.components(separatedBy: " | ")
            return parts.count == 3 && parts[1] == "alertes" ? parts[2] : nil
        }
    }

    func tearDown() {
        alertes.forEach { $0.stop() }
        presences.forEach { $0.stop() }
        reglages.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: dossier)
    }
}

@MainActor @Suite(.serialized) struct AlertesMacTests {
    // MARK: - La présence

    @Test func thePresenceFollowsTheLockAtOnce() async throws {
        let banc = Banc(inactivite: 0)
        defer { banc.tearDown() }
        // Le relevé périodique est loin : seule la notification peut changer la présence ici.
        let presence = banc.presence(intervalle: .seconds(3600))
        presence.start()
        #expect(presence.presence == .devant)
        banc.reel.verrouillee = true
        banc.centre.post(name: nomVerrouillee, object: nil)
        try #require(await eventually { presence.presence == .absent })
        banc.reel.verrouillee = false
        banc.centre.post(name: nomDeverrouillee, object: nil)
        try #require(await eventually { presence.presence == .devant })
        // Arrêtée, elle n'écoute plus.
        presence.stop()
        banc.reel.verrouillee = true
        banc.centre.post(name: nomVerrouillee, object: nil)
        try await Task.sleep(for: .milliseconds(150))
        #expect(presence.presence == .devant)
    }

    @Test func thePresenceTurnsAbsentAtThreeHundredSeconds() async throws {
        let banc = Banc(inactivite: 299)
        defer { banc.tearDown() }
        let presence = banc.presence(intervalle: .milliseconds(10))
        presence.start()
        #expect(presence.presence == .devant)
        try await Task.sleep(for: .milliseconds(100))
        #expect(presence.presence == .devant)
        banc.reel.inactivite = 300
        try #require(await eventually { presence.presence == .absent })
        banc.reel.inactivite = 0
        try #require(await eventually { presence.presence == .devant })
        // Un verrou sans silence d'entrée suffit aussi, relevé par la minuterie.
        banc.reel.verrouillee = true
        try #require(await eventually { presence.presence == .absent })
    }

    @Test func thePresenceReadsTheStateAtStartAndOnDemand() {
        let banc = Banc(inactivite: 400)
        defer { banc.tearDown() }
        let presence = banc.presence()
        #expect(presence.presence == .absent)
        banc.reel.inactivite = 5
        #expect(presence.presence == .absent)
        presence.relever()
        #expect(presence.presence == .devant)
    }

    @Test func theLockedKeyIsPresentOnlyWhenTheSessionIsLocked() {
        #expect(!PresenceMac.verrouillee(dans: nil))
        #expect(!PresenceMac.verrouillee(dans: [:]))
        #expect(!PresenceMac.verrouillee(dans: ["kCGSSessionUserIDKey": 501]))
        #expect(PresenceMac.verrouillee(dans: ["CGSSessionScreenIsLocked": 1]))
        #expect(PresenceMac.verrouillee(dans: ["CGSSessionScreenIsLocked": true, "kCGSSessionUserIDKey": 501]))
        #expect(!PresenceMac.verrouillee(dans: ["CGSSessionScreenIsLocked": false]))
    }

    @Test func theSystemReadsAnswer() {
        let seconds = PresenceMac.inactiviteSysteme()
        #expect(seconds >= 0 && seconds.isFinite)
        _ = PresenceMac.sessionVerrouillee()
    }

    // MARK: - La règle sur le Mac

    @Test func aWaitBecomesAnAlertTwoMinutesLaterWhenAbsent() throws {
        let banc = Banc(inactivite: 400)
        defer { banc.tearDown() }
        banc.source.input = entree(waits: [question()])
        let alertes = banc.creer()
        banc.reel.maintenant = t0.addingTimeInterval(119)
        alertes.evaluer()
        #expect(alertes.voulue == nil)
        banc.reel.maintenant = t0.addingTimeInterval(120)
        alertes.evaluer()
        let voulue = try #require(alertes.voulue)
        #expect(voulue.niveau == .actif)
        #expect(voulue.nombre == 1)
        #expect(voulue.nom == RecordNaming.alerte(creeeLe: t0.addingTimeInterval(120)))
        #expect(voulue.feuille == RecordNaming.feuille(mac: monMac, key: "~/Dev/depot-a/a.md"))
        #expect(voulue.titreFeuille == "a.md")
        #expect(voulue.question == "Une question ?")
        #expect(voulue.depuis == t0)
        // Le même état, plus tard : rien ne change.
        banc.reel.maintenant = t0.addingTimeInterval(900)
        alertes.evaluer()
        #expect(alertes.voulue == voulue)
    }

    @Test func nothingIsWantedWhileDjokoIsInFront() {
        let banc = Banc(inactivite: 10)
        defer { banc.tearDown() }
        banc.source.input = entree(waits: [question()])
        let alertes = banc.creer()
        banc.reel.maintenant = t0.addingTimeInterval(600)
        alertes.evaluer()
        #expect(alertes.voulue == nil)
        // Il s'en va : ce qui attend depuis plus de 2 min part aussitôt.
        banc.reel.inactivite = 300
        banc.presences[0].relever()
        alertes.evaluer()
        #expect(alertes.voulue?.nombre == 1)
    }

    /// Il revient devant le Mac : l'alerte voulue tombe (journal « aucune ») ; il repart : ce qui attend encore se
    /// réannonce en silence sous un nom neuf, sans nouveau son.
    @Test func comingBackRetractsTheAlertAndLeavingReannouncesItSilently() throws {
        let banc = Banc(inactivite: 400)
        defer { banc.tearDown() }
        banc.source.input = entree(waits: [question()])
        let alertes = banc.creer()
        banc.reel.maintenant = t0.addingTimeInterval(120)
        alertes.evaluer()
        #expect(try #require(alertes.voulue).niveau == .actif)
        banc.reel.inactivite = 5
        banc.presences[0].relever()
        banc.reel.maintenant = t0.addingTimeInterval(2_000)
        alertes.evaluer()
        #expect(alertes.voulue == nil)
        let memoire = try JSONDecoder().decode(MemoireAlertes.self, from: try #require(banc.reglages.data(forKey: "alertesMemoire")))
        #expect(memoire.courante == nil)
        #expect(memoire.derniereSonore == t0.addingTimeInterval(120))
        #expect(memoire.annoncees.count == 1)
        #expect(banc.details().last == "aucune")
        banc.reel.inactivite = 400
        banc.presences[0].relever()
        banc.reel.maintenant = t0.addingTimeInterval(2_100)
        alertes.evaluer()
        let voulue = try #require(alertes.voulue)
        #expect(voulue.niveau == .passif)
        #expect(voulue.nombre == 1)
        #expect(voulue.nom == RecordNaming.alerte(creeeLe: t0.addingTimeInterval(2_100)))
    }

    @Test func aLockedSessionIsAbsentWhateverTheInactivity() {
        let banc = Banc(inactivite: 0)
        defer { banc.tearDown() }
        banc.reel.verrouillee = true
        banc.source.input = entree(waits: [question()])
        let alertes = banc.creer()
        banc.reel.maintenant = t0.addingTimeInterval(120)
        alertes.evaluer()
        #expect(alertes.voulue != nil)
    }

    @Test func nothingHappensBeforeTheModelHasRead() {
        let banc = Banc()
        defer { banc.tearDown() }
        let alertes = banc.creer()
        banc.reel.maintenant = t0.addingTimeInterval(600)
        alertes.evaluer()
        #expect(alertes.voulue == nil)
        #expect(banc.details().isEmpty)
        #expect(banc.reglages.data(forKey: "alertesMemoire") == nil)
    }

    @Test func theMemoryIsStoredInTheSettings() throws {
        let banc = Banc()
        defer { banc.tearDown() }
        banc.source.input = entree(waits: [question()])
        let alertes = banc.creer()
        banc.reel.maintenant = t0.addingTimeInterval(120)
        alertes.evaluer()
        let voulue = try #require(alertes.voulue)
        let data = try #require(banc.reglages.data(forKey: "alertesMemoire"))
        let memoire = try JSONDecoder().decode(MemoireAlertes.self, from: data)
        #expect(memoire.courante == voulue)
        #expect(memoire.annoncees == [RecordNaming.attente(sessionID: "session-1", turn: "tour-1", since: t0)])
        #expect(memoire.derniereSonore == t0.addingTimeInterval(120))
        // Une alerte qui tombe se range aussi.
        banc.source.input = entree()
        alertes.evaluer()
        #expect(alertes.voulue == nil)
        let apres = try JSONDecoder().decode(MemoireAlertes.self, from: try #require(banc.reglages.data(forKey: "alertesMemoire")))
        #expect(apres.courante == nil)
        #expect(apres.annoncees.isEmpty)
        #expect(apres.derniereSonore == t0.addingTimeInterval(120))
    }

    @Test func aRestartNeitherRingsAgainNorReannounces() throws {
        let banc = Banc()
        defer { banc.tearDown() }
        banc.source.input = entree(waits: [question()])
        let avant = banc.creer()
        banc.reel.maintenant = t0.addingTimeInterval(120)
        avant.evaluer()
        let premiere = try #require(avant.voulue)
        avant.stop()
        let lignesAvant = banc.details().filter { $0.hasPrefix("alerte ") }.count
        #expect(lignesAvant == 1)

        // Jalons redémarre : mêmes réglages, une présence neuve (absent, comme avant).
        let apres = banc.creer(presence: banc.presence())
        #expect(apres.voulue == premiere)
        banc.reel.maintenant = t0.addingTimeInterval(140)
        apres.evaluer()
        #expect(apres.voulue == premiere)
        #expect(banc.details().filter { $0.hasPrefix("alerte ") }.count == lignesAvant)

        // La mémoire du dernier son survit aussi : une attente neuve, 3 min plus tard, ne sonne pas.
        banc.source.input = entree(waits: [question(), question("Autre question ?", session: "session-2",
                                                                depuis: t0.addingTimeInterval(200))])
        banc.reel.maintenant = t0.addingTimeInterval(330)
        apres.evaluer()
        let seconde = try #require(apres.voulue)
        #expect(seconde.nombre == 2)
        #expect(seconde.niveau == .passif)
        #expect(seconde.nom != premiere.nom)
        #expect(seconde.question == "Autre question ?")
    }

    @Test func aFreshStartWithoutMemoryRingsOnce() throws {
        let banc = Banc()
        defer { banc.tearDown() }
        banc.source.input = entree(waits: [question()])
        let alertes = banc.creer()
        #expect(alertes.voulue == nil)
        banc.reel.maintenant = t0.addingTimeInterval(120)
        alertes.evaluer()
        #expect(alertes.voulue?.niveau == .actif)
    }

    @Test func anIncompleteReadingKeepsTheAlertAndAnnouncesNothing() throws {
        let banc = Banc()
        defer { banc.tearDown() }
        banc.source.input = entree(waits: [question()])
        let alertes = banc.creer()
        banc.reel.maintenant = t0.addingTimeInterval(120)
        alertes.evaluer()
        let voulue = try #require(alertes.voulue)
        banc.source.input = entree(waits: [], complete: false)
        alertes.evaluer()
        #expect(alertes.voulue == voulue)
        #expect(!banc.details().contains("aucune"))
    }

    // MARK: - Les déclencheurs

    @Test func anObservedChangeOfTheInputOrThePresenceReevaluates() async throws {
        let banc = Banc(inactivite: 10)
        defer { banc.tearDown() }
        banc.source.input = entree()
        let presence = banc.presence()
        let alertes = banc.creer(presence: presence)
        banc.reel.maintenant = t0.addingTimeInterval(200)
        alertes.start()
        // Une attente de plus de 2 min arrive, Djoko est devant : rien.
        banc.source.input = entree(waits: [question()])
        try await Task.sleep(for: .milliseconds(100))
        #expect(alertes.voulue == nil)
        // Il s'en va (le relevé de la présence change) : l'alerte suit sans autre geste.
        banc.reel.inactivite = 400
        presence.relever()
        try #require(await eventually { alertes.voulue != nil })
        // Une attente neuve de plus, quand il est absent : réévaluée aussi.
        banc.source.input = entree(waits: [question(), question("Autre ?", session: "session-2",
                                                                depuis: t0.addingTimeInterval(10))])
        try #require(await eventually { alertes.voulue?.nombre == 2 })
    }

    @Test func aStoppedAlertsMacStopsReacting() async throws {
        let banc = Banc()
        defer { banc.tearDown() }
        banc.source.input = entree()
        let alertes = banc.creer()
        banc.reel.maintenant = t0.addingTimeInterval(200)
        alertes.start()
        alertes.stop()
        banc.source.input = entree(waits: [question()])
        try await Task.sleep(for: .milliseconds(150))
        #expect(alertes.voulue == nil)
    }

    /// `start` démarre la présence : le verrou de la session suffit à faire partir l'alerte, sans relevé à la main.
    @Test func theAlertsFollowTheLockAtOnce() async throws {
        let banc = Banc(inactivite: 0)
        defer { banc.tearDown() }
        banc.reel.maintenant = t0.addingTimeInterval(200)
        banc.source.input = entree(waits: [question()])
        let alertes = banc.creer()
        alertes.start()
        try await Task.sleep(for: .milliseconds(100))
        #expect(alertes.voulue == nil)
        banc.reel.verrouillee = true
        banc.centre.post(name: nomVerrouillee, object: nil)
        try #require(await eventually { alertes.voulue != nil })
    }

    /// `stop` arrête aussi la présence : plus d'écoute de la notification de verrou.
    @Test func stoppingTheAlertsStopsThePresence() async throws {
        let banc = Banc(inactivite: 0)
        defer { banc.tearDown() }
        let presence = banc.presence()
        let alertes = banc.creer(presence: presence)
        alertes.start()
        alertes.stop()
        banc.reel.verrouillee = true
        banc.centre.post(name: nomVerrouillee, object: nil)
        try await Task.sleep(for: .milliseconds(150))
        #expect(presence.presence == .devant)
    }

    @Test func aTimerReevaluatesWhenTheYoungestWaitTurnsTwoMinutesOld() async throws {
        let banc = Banc()
        defer { banc.tearDown() }
        // L'attente a 30 s : elle sera due dans 90 s.
        banc.reel.maintenant = t0.addingTimeInterval(30)
        banc.source.input = entree(waits: [question()])
        let demandes = Demandes()
        let reel = banc.reel
        let alertes = banc.creer(dormir: { duree in
            // La première attente avance l'horloge de ce qu'elle a demandé, puis rend la main ; les suivantes dorment.
            if demandes.ajouter(duree) == 1 {
                reel.maintenant = reel.maintenant.addingTimeInterval(90)
                return
            }
            try await Task.sleep(for: .seconds(3600))
        })
        alertes.start()
        try #require(await eventually { alertes.voulue != nil })
        #expect(demandes.toutes == [.seconds(90)])
        #expect(alertes.voulue?.nom == RecordNaming.alerte(creeeLe: t0.addingTimeInterval(120)))
    }

    @Test func noTimerRunsWhileDjokoIsInFront() async throws {
        let banc = Banc(inactivite: 10)
        defer { banc.tearDown() }
        banc.reel.maintenant = t0.addingTimeInterval(30)
        banc.source.input = entree(waits: [question()])
        let demandes = Demandes()
        let alertes = banc.creer(dormir: { duree in
            _ = demandes.ajouter(duree)
            try await Task.sleep(for: .seconds(3600))
        })
        alertes.start()
        try await Task.sleep(for: .milliseconds(150))
        #expect(demandes.toutes.isEmpty)
        alertes.stop()
    }

    // MARK: - Le journal

    @Test func theJournalNamesNoTitleNorQuestion() async throws {
        let banc = Banc(inactivite: 0)
        defer { banc.tearDown() }
        let presence = banc.presence()
        let alertes = banc.creer(presence: presence)
        banc.reel.maintenant = t0.addingTimeInterval(200)
        let attente = question(questionMarque)
        banc.source.input = entree(titreMarque, waits: [attente])
        alertes.start()
        #expect(banc.details().isEmpty)
        // Djoko s'en va : présence, puis alerte.
        banc.reel.inactivite = 7_531
        presence.relever()
        try #require(await eventually { banc.details().count == 2 })
        let nom = RecordNaming.alerte(creeeLe: t0.addingTimeInterval(200))
        #expect(banc.details() == ["presence etat=absent", "alerte niveau=actif nombre=1 enregistrement=\(nom)"])
        // Il revient : la présence se dit, puis l'alerte se retire.
        banc.reel.inactivite = 0
        presence.relever()
        try #require(await eventually { banc.details().count == 4 })
        #expect(banc.details()[2] == "presence etat=devant")
        #expect(banc.details()[3] == "aucune")
        // L'attente se règle pendant qu'il est devant : il n'y a plus rien à retirer, rien de plus ne se dit.
        banc.source.input = entree(titreMarque)
        try await Task.sleep(for: .milliseconds(150))
        #expect(banc.details().count == 4)

        let texte = banc.lignes().joined(separator: "\n")
        #expect(!texte.contains(titreMarque))
        #expect(!texte.contains(questionMarque))
        #expect(!texte.contains("feuille-"))
        #expect(!texte.contains("7531"))
        #expect(banc.lignes().allSatisfy { $0.components(separatedBy: " | ").count == 3 })
    }

    @Test func theJournalSaysAChangeOfAlertWithItsCount() throws {
        let banc = Banc()
        defer { banc.tearDown() }
        banc.source.input = entree(waits: [question()])
        let alertes = banc.creer()
        banc.reel.maintenant = t0.addingTimeInterval(120)
        alertes.evaluer()
        alertes.evaluer()
        // Un second plan attend aussi : une mise à jour silencieuse avec le bon compte, sous un nom neuf.
        banc.source.input = entree(waits: [question(), question("Autre ?", session: "session-2", depuis: t0.addingTimeInterval(-10))])
        banc.reel.maintenant = t0.addingTimeInterval(200)
        alertes.evaluer()
        let lignes = banc.details()
        try #require(lignes.count == 2)
        #expect(lignes[0] == "alerte niveau=actif nombre=1 enregistrement=\(RecordNaming.alerte(creeeLe: t0.addingTimeInterval(120)))")
        #expect(lignes[1] == "alerte niveau=passif nombre=2 enregistrement=\(RecordNaming.alerte(creeeLe: t0.addingTimeInterval(200)))")
    }
}
