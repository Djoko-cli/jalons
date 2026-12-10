import Foundation
import JalonsCore
import Observation

/// Publie dans la zone iCloud l'état calculé de chaque feuille suivie et les attentes des sessions.
///
/// - Une fenêtre de regroupement : la première modification l'ouvre, les suivantes s'y joignent.
/// - Une publication à la fois : une modification reçue pendant l'une d'elles la marque à refaire.
/// - Une génération, incrémentée par un changement de compte, l'arrêt ou une zone perdue : au retour d'une écriture,
///   les résultats d'une génération périmée sont jetés.
/// - Un nouvel essai espacé (`retryBase` doublé à chaque échec, plafonné à `retryCap`), jamais une boucle serrée.
/// - Un battement : le planificateur ne réécrit que les feuilles dues.
@MainActor @Observable
final class ICloudPublisher {
    /// Délai de regroupement : 10 s, fixé par la mesure de la phase 3 (2 h d'usage réel, règle écrite avant la mesure).
    static let defaultWindow: Duration = .seconds(10)

    enum Status: Equatable {
        case waiting
        case upToDate(Date)
        case failing(since: Date, reason: String)
        case off(String)
    }

    private(set) var status: Status = .waiting
    /// Les feuilles gardées telles quelles dans iCloud parce que leur instantané est trop gros.
    private(set) var tooLarge: [TooLargeFeuille] = []

    @ObservationIgnored private let store: any PublicationStore
    @ObservationIgnored private let mac: String
    @ObservationIgnored private let home: String
    @ObservationIgnored private let input: @MainActor () -> PublicationInput?
    @ObservationIgnored private let journal: PublicationJournal?
    @ObservationIgnored private let window: Duration
    @ObservationIgnored private let heartbeatCheck: Duration
    @ObservationIgnored private let retryBase: Duration
    @ObservationIgnored private let retryCap: Duration
    @ObservationIgnored private let requestLimit: (records: Int, bytes: Int)
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let fuseau: TimeZone
    /// Ce que l'éditeur garde vivant toute sa vie : le verrou de la Tâche 6.
    @ObservationIgnored private let resource: AnyObject?

    @ObservationIgnored private var started = false
    /// Change à chaque `start` et `stop` : une inscription d'observation d'avant ne fait plus rien.
    @ObservationIgnored private var epoch = 0
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var running = false
    @ObservationIgnored private var redo = false
    @ObservationIgnored private var redoReason: String?
    @ObservationIgnored private var zoneRead = false
    /// La zone a déjà été refaite une fois depuis la dernière réussite : le second `zoneMissing` suit le nouvel essai.
    @ObservationIgnored private var zoneRetried = false
    @ObservationIgnored private var mirror: [String: MirrorEntry] = [:]
    @ObservationIgnored private var lastDesired: [String: (kind: RecordKind, digest: Data)]?
    /// Les feuilles trop grandes déjà dites au journal à la publication précédente : une ligne `taille` à l'entrée seulement.
    @ObservationIgnored private var saidTooLarge: Set<String> = []
    @ObservationIgnored private var failureCount = 0
    @ObservationIgnored private var failingSince: Date?
    /// Posé quand la publication est arrêtée (`off`) : seule `accountChanged()` en sort.
    @ObservationIgnored private var halted = false
    @ObservationIgnored private var windowTask: Task<Void, Never>?
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var heartbeatTask: Task<Void, Never>?

    init(store: any PublicationStore, mac: String, home: String, input: @escaping @MainActor () -> PublicationInput?,
         journal: PublicationJournal?, window: Duration = ICloudPublisher.defaultWindow,
         heartbeatCheck: Duration = .seconds(60), retryBase: Duration = .seconds(5), retryCap: Duration = .seconds(300),
         requestLimit: (records: Int, bytes: Int) = (400, 1_500_000), now: @escaping () -> Date = Date.init,
         fuseau: TimeZone = .current, holding resource: AnyObject? = nil) {
        self.fuseau = fuseau
        self.store = store
        self.mac = mac
        self.home = home
        self.input = input
        self.journal = journal
        self.window = window
        self.heartbeatCheck = heartbeatCheck
        self.retryBase = retryBase
        self.retryCap = retryCap
        self.requestLimit = requestLimit
        self.now = now
        self.resource = resource
    }

    // MARK: - Ligne du menu

    var menuLine: String? {
        switch status {
        case .waiting, .upToDate:
            guard let big = tooLarge.first else { return nil }
            return "Feuille trop grande pour iCloud, non publiée : \(big.specName) (\(big.bytes / 1000) Ko)"
        case .failing(let since, let reason):
            return "Publication iCloud en échec depuis \(Wording.heureDatee(since, maintenant: now(), fuseau: fuseau)) : \(reason)"
        case .off(let reason):
            return "iCloud indisponible, rien n'est publié : \(reason)"
        }
    }

    // MARK: - Cycle de vie

    func start() {
        guard !started else { return }
        started = true
        epoch += 1
        journal?.write("depart", "mac=\(mac) fenetre_s=\(Self.seconds(window)) battement_s=\(Self.seconds(heartbeatCheck))")
        observe(initial: true)
        let beat = heartbeatCheck
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: beat) } catch { return }
                guard let self else { return }
                requestPublication(reason: "battement")
            }
        }
        requestPublication(reason: "depart")
    }

    func stop() {
        guard started else { return }
        started = false
        epoch += 1
        generation += 1
        windowTask?.cancel()
        windowTask = nil
        retryTask?.cancel()
        retryTask = nil
        heartbeatTask?.cancel()
        heartbeatTask = nil
        journal?.write("arret", "")
    }

    /// Le compte iCloud a changé (ou s'est connecté) : tout ce qu'on savait de la zone est périmé.
    func accountChanged() {
        guard started else { return }
        generation += 1
        mirror = [:]
        zoneRead = false
        zoneRetried = false
        failureCount = 0
        failingSince = nil
        halted = false
        retryTask?.cancel()
        retryTask = nil
        status = .waiting
        requestPublication(reason: "compte")
        if running { redoReason = "compte" }
    }

    /// Ouvre la fenêtre de regroupement, ou s'y joint. Pendant une publication, la marque à refaire. Pendant l'attente
    /// d'un nouvel essai, ne fait rien : l'essai publiera l'état du moment.
    func requestPublication(reason: String) {
        guard started, !halted else { return }
        if running {
            redo = true
            if redoReason == nil { redoReason = reason }
            return
        }
        guard retryTask == nil, windowTask == nil else { return }
        let wait = window
        windowTask = Task { [weak self] in
            do { try await Task.sleep(for: wait) } catch { return }
            self?.windowElapsed(reason: reason)
        }
    }

    private func windowElapsed(reason: String) {
        windowTask = nil
        guard started, !halted else { return }
        if running {
            redo = true
            if redoReason == nil { redoReason = reason }
            return
        }
        startRun(reason: reason)
    }

    private func retryElapsed() {
        retryTask = nil
        guard started, !halted else { return }
        if running {
            redo = true
            if redoReason == nil { redoReason = "nouvel-essai" }
            return
        }
        startRun(reason: "nouvel-essai")
    }

    private func startRun(reason: String) {
        running = true
        Task { [weak self] in await self?.runLoop(reason: reason) }
    }

    // MARK: - Observation des entrées

    /// Lit les entrées sous suivi et se réinscrit : la lecture et l'inscription sont une seule étape, sans trou.
    /// Dans `onChange`, rien ne se lit (il part avant la modification) : une tâche `@MainActor` s'en charge.
    private func observe(initial: Bool) {
        guard started else { return }
        let mine = epoch
        var current: PublicationInput?
        withObservationTracking {
            current = input()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, started, epoch == mine else { return }
                observe(initial: false)
            }
        }
        inspect(current, initial: initial)
    }

    /// Compare les `digest` à ceux du dernier calcul ; au moindre écart, écrit `changement` et demande une publication.
    private func inspect(_ current: PublicationInput?, initial: Bool) {
        guard let current else { return }
        let desired: [DesiredRecord]
        do {
            desired = try PublicationPlanner.desired(current, home: home, mac: mac)
        } catch {
            // La publication elle-même rapportera l'échec d'encodage.
            if !initial { requestPublication(reason: "changement") }
            return
        }
        var fresh: [String: (kind: RecordKind, digest: Data)] = [:]
        for record in desired { fresh[record.name] = (record.kind, record.digest) }
        let previous = lastDesired
        lastDesired = fresh
        if initial, previous == nil { return }
        var feuilles = 0
        var attentes = 0
        var alertes = 0
        for name in Set(fresh.keys).union(previous.map { Array($0.keys) } ?? []) {
            let before = previous?[name]
            let after = fresh[name]
            guard before?.digest != after?.digest else { continue }
            switch (after ?? before)?.kind {
            case .feuille?: feuilles += 1
            case .attente?: attentes += 1
            case .alerte?: alertes += 1
            case nil: break
            }
        }
        guard feuilles + attentes + alertes > 0 else { return }
        journal?.write("changement", "feuilles=\(feuilles) attentes=\(attentes) alertes=\(alertes)")
        requestPublication(reason: "changement")
    }

    // MARK: - Une publication à la fois

    private enum Outcome {
        case finished
        case stale
        case again(String)
        case stopped
    }

    private func runLoop(reason first: String) async {
        var reason = first
        loop: while started {
            redo = false
            redoReason = nil
            switch await publishOnce(reason: reason) {
            case .finished, .stale:
                guard redo else { break loop }
                reason = redoReason ?? "changement"
            case .again(let next):
                reason = next
            case .stopped:
                break loop
            }
        }
        running = false
    }

    private func publishOnce(reason: String) async -> Outcome {
        guard input() != nil else { return .finished }
        let captured = generation
        let began = ContinuousClock.now
        do {
            if !zoneRead {
                try await store.prepare()
                let all = try await store.fetchAll()
                guard captured == generation else { return .stale }
                ingest(all)
            }
            guard let current = input() else { return .finished }
            let desired = try PublicationPlanner.desired(current, home: home, mac: mac)
            let plan = PublicationPlanner.plan(desired: desired, mirror: mirror, sessionsComplete: current.sessionsComplete,
                                               now: now())
            tooLarge = plan.tooLarge
            for big in plan.tooLarge where !saidTooLarge.contains(big.name) {
                journal?.write("taille", "feuille=\(big.name) octets=\(big.bytes)")
            }
            saidTooLarge = Set(plan.tooLarge.map(\.name))
            if plan.saves.isEmpty, plan.deletes.isEmpty {
                succeed()
                return .finished
            }
            let report = await send(plan, generation: captured)
            if report.stale { return .stale }
            if report.written + report.deleted > 0 {
                let kept = plan.keptWaits.count
                let milliseconds = Int(began.duration(to: .now) / .milliseconds(1))
                journal?.write("publication", "raison=\(reason) enregistrees=\(report.written) effacees=\(report.deleted)"
                    + " octets=\(report.bytes) duree_ms=\(milliseconds) lots=\(report.batches)"
                    + (kept > 0 ? " gardees=\(kept)" : ""))
            }
            if let failure = Self.worst(report.failures) { return handle(failure) }
            succeed()
            return .finished
        } catch let failure as StoreFailure {
            guard captured == generation else { return .stale }
            return handle(failure)
        } catch is CancellationError {
            return .stale
        } catch {
            guard captured == generation else { return .stale }
            return handle(.permanent("encodage"))
        }
    }

    /// Le miroir reçoit les enregistrements de ce Mac, sans `digest` : tout sera réécrit une fois. Ceux d'un autre Mac,
    /// ou d'un genre inconnu, n'y entrent jamais : le Mac ne les touche pas.
    private func ingest(_ records: [StoredRecord]) {
        var own = 0
        for record in records where record.mac == mac {
            guard let kind = record.kind else { continue }
            mirror[record.name] = MirrorEntry(kind: kind, digest: nil, publishedAt: record.publishedAt)
            own += 1
        }
        zoneRead = true
        journal?.write("zone", "enregistrements=\(records.count) de_ce_mac=\(own)")
    }

    private func succeed() {
        failureCount = 0
        zoneRetried = false
        failingSince = nil
        status = .upToDate(now())
    }

    // MARK: - Écriture par lots

    private struct Batch {
        var saves: [DesiredRecord] = []
        var deletes: [String] = []
        var count: Int { saves.count + deletes.count }
    }

    private struct SendReport {
        var written = 0
        var deleted = 0
        var bytes = 0
        var batches = 0
        var failures: [StoreFailure] = []
        var stale = false
    }

    private func send(_ plan: PublicationPlan, generation captured: Int) async -> SendReport {
        var report = SendReport()
        var queue = batches(of: plan)
        while !queue.isEmpty {
            guard started, captured == generation else {
                report.stale = true
                return report
            }
            let batch = queue.removeFirst()
            let stamp = now()
            do {
                let results = try await store.apply(saves: batch.saves, deletes: batch.deletes, mac: mac, publishedAt: stamp)
                guard captured == generation else {
                    report.stale = true
                    return report
                }
                report.batches += 1
                absorb(results, of: batch, stamp: stamp, into: &report)
            } catch let failure as StoreFailure {
                guard captured == generation else {
                    report.stale = true
                    return report
                }
                if failure == .requestTooLarge {
                    if batch.count > 1 {
                        let (first, second) = Self.split(batch)
                        queue.insert(contentsOf: [first, second], at: 0)
                    } else {
                        report.failures.append(.permanent(StoreFailure.tropGros))
                    }
                    continue
                }
                report.failures.append(failure)
                return report
            } catch {
                if Task.isCancelled || captured != generation { report.stale = true } else {
                    report.failures.append(.permanent("inconnu"))
                }
                return report
            }
        }
        return report
    }

    /// Met le miroir à jour enregistrement par enregistrement : réussite, il est mis à jour ; effacement, il est retiré ;
    /// échec, rien ne change.
    private func absorb(_ results: [String: Result<Void, StoreFailure>], of batch: Batch, stamp: Date,
                        into report: inout SendReport) {
        for save in batch.saves {
            switch results[save.name] {
            case .success?:
                mirror[save.name] = MirrorEntry(kind: save.kind, digest: save.digest, publishedAt: stamp)
                report.written += 1
                report.bytes += Self.size(of: save)
            case .failure(let failure)?:
                report.failures.append(failure)
            case nil:
                report.failures.append(.permanent("sans-resultat"))
            }
        }
        for name in batch.deletes {
            switch results[name] {
            case .success?:
                mirror[name] = nil
                report.deleted += 1
            case .failure(let failure)?:
                report.failures.append(failure)
            case nil:
                report.failures.append(.permanent("sans-resultat"))
            }
        }
    }

    /// Des lots d'au plus `requestLimit.records` enregistrements et `requestLimit.bytes` octets d'instantanés.
    private func batches(of plan: PublicationPlan) -> [Batch] {
        let maxRecords = max(1, requestLimit.records)
        var result: [Batch] = []
        var current = Batch()
        var bytes = 0
        func flush() {
            if current.count > 0 { result.append(current) }
            current = Batch()
            bytes = 0
        }
        for save in plan.saves {
            let size = Self.size(of: save)
            if current.count > 0, current.count >= maxRecords || bytes + size > requestLimit.bytes { flush() }
            current.saves.append(save)
            bytes += size
        }
        for name in plan.deletes {
            if current.count > 0, current.count >= maxRecords { flush() }
            current.deletes.append(name)
        }
        flush()
        return result
    }

    private static func split(_ batch: Batch) -> (Batch, Batch) {
        var first = Batch()
        var second = Batch()
        let half = (batch.count + 1) / 2
        for (index, save) in batch.saves.enumerated() {
            if index < half { first.saves.append(save) } else { second.saves.append(save) }
        }
        for (offset, name) in batch.deletes.enumerated() {
            if batch.saves.count + offset < half { first.deletes.append(name) } else { second.deletes.append(name) }
        }
        return (first, second)
    }

    private static func size(of record: DesiredRecord) -> Int {
        switch record.payload {
        case .feuille(_, let instantane, _): instantane.count
        case .attente(_, let titreFeuille, let question, _): titreFeuille.utf8.count + question.utf8.count
        case .alerte(let alerte): alerte.titreFeuille.utf8.count + alerte.question.utf8.count
        }
    }

    // MARK: - Échecs

    /// L'échec qui commande : la zone effacée, puis le compte absent, puis la zone perdue, puis le premier autre.
    private static func worst(_ failures: [StoreFailure]) -> StoreFailure? {
        failures.enumerated().min { ($0.element.priority, $0.offset) < ($1.element.priority, $1.offset) }?.element
    }

    private func handle(_ failure: StoreFailure) -> Outcome {
        switch failure {
        case .zoneDeletedByUser:
            return turnOff("données iCloud de Jalons effacées dans les réglages", failure)
        case .noAccount:
            return turnOff("aucun compte iCloud sur ce Mac", failure)
        case .zoneMissing where !zoneRetried:
            zoneRetried = true
            mirror = [:]
            zoneRead = false
            generation += 1
            journal?.write("echec", "code=\(failure.code) detail=- nouvel_essai_s=0")
            return .again("zone")
        case .zoneMissing:
            // Le second échec de suite attend le délai, mais la zone se prépare de nouveau à l'essai suivant.
            mirror = [:]
            zoneRead = false
            generation += 1
            return scheduleRetry(failure)
        case .requestTooLarge, .transient, .permanent:
            return scheduleRetry(failure)
        }
    }

    private func turnOff(_ reason: String, _ failure: StoreFailure) -> Outcome {
        halted = true
        windowTask?.cancel()
        windowTask = nil
        retryTask?.cancel()
        retryTask = nil
        status = .off(reason)
        journal?.write("echec", "code=\(failure.code) detail=- nouvel_essai_s=-")
        return .stopped
    }

    private func scheduleRetry(_ failure: StoreFailure) -> Outcome {
        failureCount += 1
        let exponent = Double(min(failureCount - 1, 30))
        var delay = Self.seconds(of: retryBase) * pow(2, exponent)
        if case .transient(let after?, _) = failure { delay = max(delay, after) }
        delay = min(delay, Self.seconds(of: retryCap))
        let since = failingSince ?? now()
        failingSince = since
        status = .failing(since: since, reason: failure.reason)
        journal?.write("echec", "code=\(failure.code) detail=\(failure.detail) nouvel_essai_s=\(Self.format(delay))")
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            self?.retryElapsed()
        }
        return .stopped
    }

    // MARK: - Durées

    private static func seconds(of duration: Duration) -> Double {
        Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    }

    private static func seconds(_ duration: Duration) -> String { format(seconds(of: duration)) }

    private static func format(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%g", value)
    }
}

private extension StoreFailure {
    /// Le code d'un enregistrement seul que le serveur refuse pour sa taille ; le menu le dit en français.
    static let tropGros = "enregistrement_trop_gros"

    /// Le cas, tel que le journal l'écrit.
    var code: String {
        switch self {
        case .zoneMissing: "zoneMissing"
        case .zoneDeletedByUser: "zoneDeletedByUser"
        case .noAccount: "noAccount"
        case .requestTooLarge: "requestTooLarge"
        case .transient: "transient"
        case .permanent: "permanent"
        }
    }

    /// Le code d'erreur du magasin (`CKError` pour un échec passager), réduit à des caractères sûrs : jamais autre chose qu'un code dans le journal.
    var detail: String {
        let text: String
        switch self {
        case .permanent(let reason): text = reason
        case .transient(_, let code?): return String(code)
        default: return "-"
        }
        let safe = String(text.unicodeScalars.prefix(60).map { scalar -> Character in
            let ok = ("A"..."Z").contains(scalar) || ("a"..."z").contains(scalar) || ("0"..."9").contains(scalar)
                || scalar == "_" || scalar == "-" || scalar == "."
            return ok ? Character(scalar) : "_"
        })
        return safe.isEmpty ? "-" : safe
    }

    /// Ce que le menu dit, en français ; jamais le texte du magasin.
    var reason: String {
        switch self {
        case .transient: "iCloud ne répond pas"
        case .permanent(let code): code == Self.tropGros ? "un enregistrement est trop gros pour iCloud" : "iCloud a refusé l'écriture"
        case .requestTooLarge: "requête trop grosse pour iCloud"
        case .zoneMissing: "zone iCloud introuvable"
        case .zoneDeletedByUser: "données iCloud de Jalons effacées dans les réglages"
        case .noAccount: "aucun compte iCloud sur ce Mac"
        }
    }

    /// 0 commande avant 3 : la zone effacée, puis le compte absent, puis la zone perdue, puis le reste.
    var priority: Int {
        switch self {
        case .zoneDeletedByUser: 0
        case .noAccount: 1
        case .zoneMissing: 2
        case .requestTooLarge, .transient, .permanent: 3
        }
    }
}
