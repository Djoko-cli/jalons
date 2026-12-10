import CryptoKit
import Foundation
import JalonsCore
import JalonsSnapshot
import Observation
import Testing
@testable import Jalons

// Le suivi en direct sur le Mac, avec un lecteur, un envoyeur, une clé, une équipe et une horloge factices. Jetons,
// clés, équipe, chemins et titres sont inventés ou générés par le test ; le seul test qui touche au transport le fait
// contre un port local fermé. Aucun test n'écrit ce qu'il cherche dans le journal.

private let home = "/maison-fictive/anna"
private let monMac = "mac-0000000000000001"
private let autreMac = "mac-0000000000000002"
private let jetonA = "0123456789abcdef0123456789abcdef"
private let jetonB = "fedcba9876543210fedcba9876543210"
private let t0 = Date(timeIntervalSince1970: 1_700_000_000)
private let nomPlan = "phase-2-inventaire.md"
private let prefixeMenu = "Activité en direct : "

private let planEnCours = """
# Plan de la phase 2

### Task 1: Préparer l'export
- [x] Étape 1
- [x] Étape 2

### Task 2: Corriger l'extracteur
- [x] Étape 1
- [ ] Étape 2

### Task 3: Rédiger la table
- [ ] Étape 1
"""

private let planTache2Faite = """
# Plan de la phase 2

### Task 1: Préparer l'export
- [x] Étape 1
- [x] Étape 2

### Task 2: Corriger l'extracteur
- [x] Étape 1
- [x] Étape 2

### Task 3: Rédiger la table
- [ ] Étape 1
"""

private let planFini = """
# Plan de la phase 2

### Task 1: Préparer l'export
- [x] Étape 1

### Task 2: Corriger l'extracteur
- [x] Étape 1
"""

private let specFictive = """
# Projet d'essai : conception

## Feuille de route

- [x] Phase 1 : socle
- [ ] Phase 2 : inventaire
- [ ] Phase 3 : noms
"""

/// Une horloge qu'on règle à la main.
private final class Horloge: @unchecked Sendable {
    private let verrou = NSLock()
    private var courant: Date
    init(_ debut: Date) { courant = debut }
    func maintenant() -> Date { verrou.withLock { courant } }
    func avancer(_ secondes: TimeInterval) { verrou.withLock { courant = courant.addingTimeInterval(secondes) } }
}

/// Le sommeil de la minuterie, remplacé : chaque appel note sa durée et attend `liberer()`.
private final class Dormeur: @unchecked Sendable {
    private let verrou = NSLock()
    private var durees: [Duration] = []
    private var attendants: [CheckedContinuation<Void, Never>] = []

    var demandees: [Duration] { verrou.withLock { durees } }

    func dormir(_ duree: Duration) async throws {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            verrou.withLock {
                durees.append(duree)
                attendants.append(continuation)
            }
        }
    }

    func liberer() {
        let tous: [CheckedContinuation<Void, Never>] = verrou.withLock {
            let all = attendants
            attendants = []
            return all
        }
        for attendant in tous { attendant.resume() }
    }
}

/// Ce que les fermetures de clé et d'équipe rendent, et combien de fois la clé a été chargée.
@MainActor
private final class Reglages {
    var cle: Result<CleAPNs, ProblemeCle> = .success(cleDeTest(1))
    var equipe: String? = "ABCDE12345"
    var chargements = 0
}

/// Une clé générée dans le test ; `jour` est la date de son fichier.
private func cleDeTest(_ jour: Double) -> CleAPNs {
    CleAPNs(idCle: "ZYXWV54321", privee: P256.Signing.PrivateKey(), empreinteFichier: Date(timeIntervalSince1970: jour))
}

@MainActor @Observable
private final class Flux {
    var input: PublicationInput?
}

/// Un envoyeur qui note l'en-tête d'autorisation et passe la main au vrai client.
private final class Espion: EnvoyeurAPNs, @unchecked Sendable {
    private let reel: ClientAPNs
    private let verrou = NSLock()
    private var autorisations: [String] = []
    init(reel: ClientAPNs) { self.reel = reel }
    var jetons: [String] { verrou.withLock { autorisations } }
    func envoyer(jeton: String, corps: Data, enTetes: [String: String],
                 environnement: EnvironnementAPNs) async -> ReponseAPNs {
        verrou.withLock { autorisations.append(String((enTetes["authorization"] ?? "").dropFirst("bearer ".count))) }
        return await reel.envoyer(jeton: jeton, corps: corps, enTetes: enTetes, environnement: environnement)
    }
    func renouvelerConnexion() { reel.renouvelerConnexion() }
}

private func fuite(_ texte: String, _ secrets: [String]) -> Bool {
    secrets.contains { !$0.isEmpty && texte.contains($0) }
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

@MainActor
private func attend(_ timeout: Duration = .seconds(3), sourceLocation: SourceLocation = #_sourceLocation,
                    _ condition: @MainActor () -> Bool) async {
    let atteint = await eventually(timeout, condition)
    #expect(atteint, sourceLocation: sourceLocation)
}

@MainActor
private final class Banc {
    let dossier: URL
    let journalURL: URL
    let magasin = FakePublicationStore()
    let fake = FakeEnvoyeurAPNs()
    let horloge = Horloge(t0)
    let dormeur = Dormeur()
    let reglages = Reglages()
    let flux = Flux()
    var nomFeuille = ""
    let suivi: SuiviEnDirect

    init(envoyeur: (any EnvoyeurAPNs)? = nil, fenetre: Duration = .milliseconds(300), relecture: Duration = .seconds(3600),
         corps: ((EnvoiSuivi, Date) throws -> Data)? = nil) throws {
        dossier = URL(fileURLWithPath: canonicalPath(FileManager.default.temporaryDirectory))
            .appendingPathComponent("jalons-suivi-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        journalURL = dossier.appendingPathComponent("publication.log")
        let reglages = self.reglages
        let flux = self.flux
        let horloge = self.horloge
        let dormeur = self.dormeur
        let lecteur = self.magasin
        let envoi: any EnvoyeurAPNs = envoyeur ?? fake
        let journal = PublicationJournal(url: journalURL)
        let cle: () -> Result<CleAPNs, ProblemeCle> = {
            reglages.chargements += 1
            return reglages.cle
        }
        if let corps {
            suivi = SuiviEnDirect(lecteur: lecteur, envoyeur: envoi, cle: cle, equipe: { reglages.equipe }, mac: monMac,
                                  home: home, input: { flux.input }, journal: journal, relecture: relecture,
                                  fenetre: fenetre, horloge: { horloge.maintenant() }, fuseau: tokyo,
                                  fabriquerCorps: corps,
                                  dormir: { try await dormeur.dormir($0) })
        } else {
            suivi = SuiviEnDirect(lecteur: lecteur, envoyeur: envoi, cle: cle, equipe: { reglages.equipe }, mac: monMac,
                                  home: home, input: { flux.input }, journal: journal, relecture: relecture,
                                  fenetre: fenetre, horloge: { horloge.maintenant() }, fuseau: tokyo,
                                  dormir: { try await dormeur.dormir($0) })
        }
    }

    /// Écrit la feuille et le plan dans un dossier jetable, les lit et pose l'entrée de la publication.
    func poser(_ plan: String, attentes: [Date] = []) throws {
        let racine = dossier.appendingPathComponent("depot", isDirectory: true)
        try? FileManager.default.removeItem(at: racine)
        let specs = racine.appendingPathComponent("docs/superpowers/specs", isDirectory: true)
        let plans = racine.appendingPathComponent("docs/superpowers/plans", isDirectory: true)
        try FileManager.default.createDirectory(at: specs, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: plans, withIntermediateDirectories: true)
        let spec = specs.appendingPathComponent("2026-01-01-projet-design.md")
        try specFictive.write(to: spec, atomically: true, encoding: .utf8)
        try plan.write(to: plans.appendingPathComponent(nomPlan), atomically: true, encoding: .utf8)
        guard case .loaded(let roadmap) = RoadmapLoader.load(specURL: spec),
              let planURL = roadmap.phases.flatMap(\.plans).first?.url else { throw CancellationError() }
        let chemin = "/depot-fictif/docs/superpowers/specs/2026-01-01-projet-design.md"
        let attentesDuPlan = attentes.enumerated().map { index, depuis in
            Wait(sessionID: "session-\(index)", sessionTitle: "Session fictive", kind: .question("Question fictive ?"),
                 since: depuis, plan: planURL, turn: "tour-\(index)")
        }
        let source = PublicationSource(
            path: chemin, state: .loaded(roadmap),
            place: WaitPlace(repository: "/depot-fictif/.git", copyRoots: ["/depot-fictif"], plansByCopy: [:]),
            watchUnavailable: false)
        let entree = PublicationInput(
            sources: [source], layout: WaitBoard.Layout(waits: attentesDuPlan.isEmpty ? [:] : [chemin: attentesDuPlan],
                                                       pointers: [:]),
            sessionsNotices: [], sessionsComplete: true, now: t0)
        let instantanes = SnapshotBuilder.roadmaps(entree, home: home)
        guard let premier = instantanes.first else { throw CancellationError() }
        nomFeuille = RecordNaming.feuille(mac: monMac, key: premier.key)
        flux.input = entree
    }

    func demande(jeton: String = jetonA, mac: String = monMac, debut: Date = t0,
                 environnement: EnvironnementAPNs = .development) -> DemandeSuivi {
        DemandeSuivi(jeton: jeton, feuille: nomFeuille, mac: mac, plan: nomPlan, debut: debut,
                     environnement: environnement, activite: "activite-fictive")
    }

    func demander(_ demande: DemandeSuivi?) {
        magasin.setDemande(demande.map { .lue($0) } ?? .absente)
    }

    /// L'état que `Suivi.etat` tire de l'entrée posée, à l'heure de l'horloge.
    func etatAttendu() -> EtatSuivi? {
        guard let entree = flux.input else { return nil }
        return Suivi.etat(SnapshotBuilder.roadmaps(entree, home: home).first, plan: nomPlan,
                          calculeLe: horloge.maintenant())
    }

    /// L'objet `aps` d'un envoi.
    func aps(_ envoi: FakeEnvoyeurAPNs.Envoi) -> [String: Any] {
        let objet = (try? JSONSerialization.jsonObject(with: envoi.corps)) as? [String: Any]
        return objet?["aps"] as? [String: Any] ?? [:]
    }

    func evenement(_ envoi: FakeEnvoyeurAPNs.Envoi) -> String? { aps(envoi)["event"] as? String }

    func etatEnvoye(_ envoi: FakeEnvoyeurAPNs.Envoi) -> EtatSuivi? {
        guard let etat = aps(envoi)["content-state"], let donnees = try? JSONSerialization.data(withJSONObject: etat)
        else { return nil }
        return try? JSONDecoder().decode(EtatSuivi.self, from: donnees)
    }

    var journalTexte: String { (try? String(contentsOf: journalURL, encoding: .utf8)) ?? "" }

    /// Les détails des lignes `activite`, sans l'horodatage.
    var activite: [String] {
        journalTexte.split(separator: "\n").compactMap { ligne in
            let parts = ligne.components(separatedBy: " | ")
            return parts.count == 3 && parts[1] == "activite" ? parts[2] : nil
        }
    }

    func compte(_ debut: String) -> Int { activite.filter { $0.hasPrefix(debut) }.count }

    func tearDown() {
        suivi.stop()
        dormeur.liberer()
        fake.ouvrirPorte()
        try? FileManager.default.removeItem(at: dossier)
    }
}

/// Le fuseau des essais : les heures du menu se lisent dans celui-ci, jamais dans celui du poste.
private let tokyo = TimeZone(identifier: "Asia/Tokyo")!

@MainActor @Suite(.serialized) struct SuiviEnDirectTests {
    @Test func withoutADemandeNothingIsSent() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.isEmpty)
        #expect(banc.suivi.menuLine == nil)
        // La clé ne se charge que pour une demande de ce Mac.
        #expect(banc.reglages.chargements == 0)
        // Le témoin : avec une demande, la même évaluation envoie.
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.reglages.chargements >= 1)
    }

    @Test func aNewDemandeIsSentAtTheFirstEvaluation() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        let envoi = try #require(banc.fake.envois.first)
        #expect(banc.fake.envois.count == 1)
        #expect(envoi.jeton == jetonA)
        #expect(envoi.environnement == .development)
        #expect(banc.evenement(envoi) == "update")
        #expect(envoi.enTetes["apns-priority"] == "10")
        #expect(envoi.enTetes["apns-topic"] == ChargeActivite.sujet)
        #expect(banc.etatEnvoye(envoi) != nil)
        #expect(banc.etatEnvoye(envoi) == banc.etatAttendu())
        let ligne = banc.activite.first { $0.hasPrefix("envoi ") }
        #expect(ligne?.hasPrefix("envoi evenement=update raison=changement priorite=10 statut=200 duree_ms=") == true)
        #expect(banc.compte("demande etat=lue debut_s=0 environnement=development") == 1)
        #expect(banc.compte("cle etat=ok") == 1)
    }

    @Test func aCheckedTaskIsSentAfterTheWindow() async throws {
        let banc = try Banc(fenetre: .milliseconds(700))
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.demander(banc.demande())
        banc.suivi.start()
        await attend { banc.fake.envois.count == 1 }
        try banc.poser(planTache2Faite)
        try await Task.sleep(for: .milliseconds(200))
        #expect(banc.fake.envois.count == 1)
        await attend(.seconds(4)) { banc.fake.envois.count == 2 }
        let envoi = try #require(banc.fake.envois.last)
        #expect(envoi.enTetes["apns-priority"] == "10")
        #expect(banc.etatEnvoye(envoi)?.tache == 3)
    }

    @Test func aWaitOfTwoMinutesEndsTheFollowOnTime() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours, attentes: [t0])
        banc.demander(banc.demande())
        banc.suivi.start()
        await attend { banc.fake.envois.count == 1 }
        #expect(banc.fake.envois.first.flatMap(banc.etatEnvoye)?.etape == .attend)
        await attend { banc.dormeur.demandees.last != nil }
        #expect(banc.dormeur.demandees.last == .seconds(120))
        banc.horloge.avancer(120)
        banc.dormeur.liberer()
        await attend { banc.fake.envois.count == 2 }
        let fin = try #require(banc.fake.envois.last)
        #expect(banc.evenement(fin) == "end")
        #expect(fin.enTetes["apns-priority"] == "10")
        // La ligne de fin s'écrit après le retour de l'envoi, que le faux note dès l'appel : on l'attend.
        await attend { banc.compte("fin raison=attente") >= 1 }
        #expect(banc.compte("fin raison=attente") == 1)
    }

    @Test func aDemandeForAnotherMacIsIgnored() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.reglages.cle = .failure(.absente)
        banc.demander(banc.demande(mac: autreMac))
        await banc.suivi.evaluer()
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.isEmpty)
        #expect(banc.suivi.menuLine == nil)
        #expect(banc.compte("demande etat=autre-mac") == 1)
        // Le témoin : la même demande pour ce Mac est servie.
        banc.reglages.cle = .success(cleDeTest(1))
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
    }

    @Test func aMissingKeySaysSoInTheMenuOnlyWhenADemandeExists() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.reglages.cle = .failure(.absente)
        await banc.suivi.evaluer()
        #expect(banc.suivi.menuLine == nil)
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        await banc.suivi.evaluer()
        #expect(banc.suivi.menuLine == prefixeMenu + "clé APNs absente")
        #expect(banc.fake.envois.isEmpty)
        #expect(banc.compte("cle etat=absente") == 1)
        banc.demander(nil)
        await banc.suivi.evaluer()
        #expect(banc.suivi.menuLine == nil)
    }

    @Test func aKeyOpenToOthersIsNamedInTheMenu() async throws {
        let cas: [(ProblemeCle, String, String)] = [
            (.droits, "clé APNs aux droits trop ouverts (600 ou 400 attendus, sans ACL qui accorde)", "droits"),
            (.illisible, "clé APNs illisible", "illisible"),
            (.plusieurs(2), "plusieurs clés APNs, une seule attendue", "plusieurs"),
        ]
        for (probleme, texte, mot) in cas {
            let banc = try Banc()
            defer { banc.tearDown() }
            try banc.poser(planEnCours)
            banc.reglages.cle = .failure(probleme)
            banc.demander(banc.demande())
            await banc.suivi.evaluer()
            #expect(banc.suivi.menuLine == prefixeMenu + texte)
            #expect(banc.fake.envois.isEmpty)
            #expect(banc.compte("cle etat=\(mot)") == 1)
        }
    }

    @Test func aKeyBackInPlaceSaysOkAndRenewsTheConnection() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.reglages.cle = .failure(.absente)
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.isEmpty)
        #expect(banc.fake.renouvellements == 0)
        banc.reglages.cle = .success(cleDeTest(1))
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.fake.renouvellements == 1)
        #expect(banc.suivi.menuLine == nil)
        #expect(banc.compte("cle etat=ok") == 1)
        // La même clé ne renouvelle rien ; un fichier daté autrement, si.
        await banc.suivi.evaluer()
        #expect(banc.fake.renouvellements == 1)
        banc.reglages.cle = .success(cleDeTest(2))
        await banc.suivi.evaluer()
        #expect(banc.fake.renouvellements == 2)
    }

    @Test func anUnsignedJalonsSaysSo() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.reglages.equipe = nil
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.suivi.menuLine == prefixeMenu + "Jalons n'est pas signée")
        #expect(banc.fake.envois.isEmpty)
        #expect(banc.compte("equipe etat=absente") == 1)
        banc.reglages.equipe = "ABCDE12345"
        await banc.suivi.evaluer()
        #expect(banc.suivi.menuLine == nil)
        #expect(banc.fake.envois.count == 1)
    }

    @Test func aDeadTokenStopsSendingUntilANewToken() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.fake.scripter([.jetonInvalide("Unregistered")])
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        try banc.poser(planTache2Faite)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        banc.demander(banc.demande(jeton: jetonB))
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 2)
        #expect(banc.fake.envois.last?.jeton == jetonB)
    }

    @Test func aRejectedKeyStopsSendingAndSaysSo() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.fake.scripter([.cle("InvalidProviderToken")])
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.suivi.menuLine == prefixeMenu + "Apple refuse la clé")
        try banc.poser(planTache2Faite)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.suivi.menuLine == prefixeMenu + "Apple refuse la clé")
        // Un fichier de clé daté autrement relance les envois.
        banc.reglages.cle = .success(cleDeTest(2))
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 2)
        #expect(banc.suivi.menuLine == nil)
    }

    @Test func anExpiredProviderTokenIsRenewed() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.fake.scripter([.authentification("ExpiredProviderToken")])
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        let premier = try #require(banc.fake.envois.first?.enTetes["authorization"])
        #expect(premier.count > 20)
        banc.horloge.avancer(1_201)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 2)
        let second = try #require(banc.fake.envois.last?.enTetes["authorization"])
        #expect(second.count > 20)
        #expect(second != premier)
    }

    @Test func aTooLargeBodyIsJournaledAndStops() async throws {
        let banc = try Banc(corps: { _, _ in throw ChargeActivite.Erreur.tropGrosse(octets: 5_000) })
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.isEmpty)
        #expect(banc.compte("refus classe=taille octets=5000") == 1)
        try banc.poser(planTache2Faite)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.isEmpty)
        #expect(banc.compte("refus classe=taille") == 1)
    }

    @Test func anUnreachableDemandeChangesNothing() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        banc.magasin.setLectureEchoue(true)
        await banc.suivi.evaluer()
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.suivi.menuLine == nil)
        #expect(banc.compte("demande etat=injoignable") == 1)
        // La mémoire est restée : rien n'a changé, rien ne repart.
        banc.magasin.setLectureEchoue(false)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
    }

    @Test func theDemandeDisappearsAndNothingIsSent() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        banc.demander(nil)
        await banc.suivi.evaluer()
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.suivi.menuLine == nil)
        #expect(banc.compte("demande etat=absente") == 1)
        // La mémoire est oubliée, l'état n'a pas bougé : la même demande de retour repart tout de même à neuf.
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 2)
    }

    @Test func anUnreadableDemandeIsJournaledOnce() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.magasin.setDemande(.illisible)
        await banc.suivi.evaluer()
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.isEmpty)
        #expect(banc.compte("demande etat=illisible") == 1)
    }

    @Test func aFinishedPlanEndsAndTheJournalSaysWhy() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planFini)
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        let envoi = try #require(banc.fake.envois.first)
        #expect(banc.fake.envois.count == 1)
        #expect(banc.evenement(envoi) == "end")
        #expect(banc.aps(envoi)["dismissal-date"] != nil)
        #expect(envoi.enTetes["apns-priority"] == "10")
        #expect(banc.compte("envoi evenement=end raison=fini priorite=10 statut=200 duree_ms=") == 1)
        #expect(banc.compte("fin raison=fini") == 1)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
    }

    @Test func aTransportFailureIsRetriedAtTheNextRead() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.fake.scripter([.transport(-1009)])
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.compte("refus classe=transport code=-1009") == 1)
        banc.horloge.avancer(60)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 2)
        #expect(banc.compte("envoi evenement=update") == 1)
        #expect(banc.suivi.menuLine == nil)
    }

    @Test func repeatedTransportFailuresSayTheTimeAfterFiveMinutes() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.fake.scripter([], parDefaut: .transport(-1009))
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.suivi.menuLine == nil)
        banc.horloge.avancer(300)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 2)
        #expect(banc.suivi.menuLine == nil)
        banc.horloge.avancer(1)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 3)
        #expect(banc.suivi.menuLine == prefixeMenu + "envoi en échec depuis 07:13")
    }

    @Test func aTransportFailureFromTheDayBeforeSaysTheDate() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.fake.scripter([], parDefaut: .transport(-1009))
        // le début de la demande est plus tard : elle reste ouverte pendant les 17 h 30 qui passent minuit à Tokyo
        banc.demander(banc.demande(debut: t0.addingTimeInterval(63_000)))
        await banc.suivi.evaluer()
        #expect(banc.suivi.menuLine == nil)
        banc.horloge.avancer(63_000)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 2)
        #expect(banc.suivi.menuLine == prefixeMenu + "envoi en échec depuis 15 nov. à 07:13")
    }

    @Test func aDefinitiveRefusalSaysSoUntilANewToken() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        let refus = ReponseAPNs.classer(statut: 400, raison: "RaisonInventee")
        #expect(refus == .definitive("RaisonInventee"))
        banc.fake.scripter([refus])
        banc.demander(banc.demande())
        // le témoin : avant tout refus, aucune ligne
        #expect(banc.suivi.menuLine == nil)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.suivi.menuLine == prefixeMenu + "Apple refuse l'envoi")
        // l'envoi reste arrêté, et la ligne avec lui, à chaque relecture
        try banc.poser(planTache2Faite)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.suivi.menuLine == prefixeMenu + "Apple refuse l'envoi")
        // une nouvelle demande (un autre jeton) efface la ligne
        banc.demander(banc.demande(jeton: jetonB))
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 2)
        #expect(banc.suivi.menuLine == nil)
    }

    @Test func aDefinitiveRefusalDisappearsWithTheDemande() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.fake.scripter([.definitive("RaisonInventee")])
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.suivi.menuLine == prefixeMenu + "Apple refuse l'envoi")
        banc.demander(nil)
        await banc.suivi.evaluer()
        #expect(banc.suivi.menuLine == nil)
    }

    @Test func aDeadTokenSaysNothingInTheMenu() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.fake.scripter([.jetonInvalide("Unregistered")])
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.suivi.menuLine == nil)
        try banc.poser(planTache2Faite)
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.suivi.menuLine == nil)
    }

    @Test func theJournalNeverHoldsTheTokenEvenOnARealFailure() async throws {
        let reel = ClientAPNs(hotes: [.development: URL(string: "https://127.0.0.1:1")!], delai: 5)
        let espion = Espion(reel: reel)
        let banc = try Banc(envoyeur: espion)
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.demander(banc.demande())
        await banc.suivi.evaluer()
        #expect(banc.activite.contains { $0.hasPrefix("refus classe=transport") })
        let jwt = try #require(espion.jetons.first)
        #expect(jwt.count > 20)
        let texte = banc.journalTexte
        #expect(texte.contains(" | activite | refus classe=transport"))
        let fuiteDansLeJournal = fuite(texte, [jetonA, jwt])
        #expect(fuiteDansLeJournal == false)
        // Le témoin : la même recherche trouve les secrets dans une copie où on les a plantés.
        let temoin = fuite(texte + "\n" + jetonA + " " + jwt, [jetonA, jwt])
        #expect(temoin == true)
        #expect(fuite(texte + jetonA, [jetonA, jwt]) == true)
        #expect(fuite(texte + jwt, [jetonA, jwt]) == true)
    }

    @Test func anEvaluationAskedDuringAnotherRunsOnceAfterIt() async throws {
        let banc = try Banc()
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.demander(banc.demande())
        banc.fake.fermerPorte()
        let premiere = Task { await banc.suivi.evaluer() }
        await attend { banc.fake.envois.count == 1 }
        try banc.poser(planTache2Faite)
        await banc.suivi.evaluer()
        await banc.suivi.evaluer()
        #expect(banc.fake.envois.count == 1)
        #expect(banc.magasin.lectureCount == 1)
        banc.fake.ouvrirPorte()
        await premiere.value
        #expect(banc.fake.envois.count == 2)
        #expect(banc.magasin.lectureCount == 2)
        #expect(banc.fake.envois.last.flatMap(banc.etatEnvoye)?.tache == 3)
    }

    @Test func stopCancelsTheTimers() async throws {
        let banc = try Banc(relecture: .milliseconds(40))
        defer { banc.tearDown() }
        try banc.poser(planEnCours)
        banc.demander(banc.demande())
        banc.suivi.start()
        await attend { banc.fake.envois.count == 1 }
        await attend { banc.magasin.lectureCount >= 4 }
        await attend { banc.dormeur.demandees.count >= 1 }
        banc.suivi.stop()
        try await Task.sleep(for: .milliseconds(150))
        let lectures = banc.magasin.lectureCount
        banc.horloge.avancer(1_300)
        banc.dormeur.liberer()
        try await Task.sleep(for: .milliseconds(300))
        #expect(banc.magasin.lectureCount == lectures)
        #expect(banc.fake.envois.count == 1)
    }
}
