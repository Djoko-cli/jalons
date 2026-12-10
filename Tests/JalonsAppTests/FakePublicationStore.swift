import Foundation
import JalonsCore
import JalonsSnapshot
@testable import Jalons

/// Une zone iCloud simulée : un dictionnaire, des compteurs, une file d'échecs et deux portes, l'une qui suspend
/// `apply`, l'autre `fetchAll`.
/// Sous verrou ; aucune valeur réelle.
final class FakePublicationStore: PublicationStore, @unchecked Sendable {
    /// Un échec à rendre au prochain `apply` accepté : levé pour toute la requête, ou rendu pour le seul premier
    /// enregistrement (les autres sont écrits).
    enum Scripted: Sendable {
        case thrown(StoreFailure)
        case forOne(StoreFailure)
    }

    struct Batch: Sendable, Equatable {
        var saves: [String]
        var deletes: [String]
        var count: Int { saves.count + deletes.count }
    }

    private enum Decision {
        case fail(StoreFailure)
        case proceed([String: Result<Void, StoreFailure>])
    }

    private let lock = NSLock()
    private var zone: [String: StoredRecord] = [:]
    private var zoneExists = true
    private var hasAccountNow = true
    private var prepares = 0
    private var fetches = 0
    private var applies = 0
    private var rejects = 0
    private var inFlightNow = 0
    private var inFlightMax = 0
    private var script: [Scripted] = []
    private var accepted: [Batch] = []
    private var times: [ContinuousClock.Instant] = []
    private var created: [String] = []
    private var recordLimit: Int?
    private var gateClosed = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var fetchGateClosed = false
    private var fetchWaiters: [CheckedContinuation<Void, Never>] = []
    private var demandeLue: LectureSuivi = .absente
    private var lectureEchoue = false
    private var lecturesFaites = 0

    // MARK: - Ce que les tests règlent

    func seed(_ records: [StoredRecord]) {
        lock.withLock { for record in records { zone[record.name] = record } }
    }

    /// La zone disparaît : toute lecture ou écriture rend `zoneMissing` jusqu'à `prepare()`.
    func dropZone() {
        lock.withLock {
            zone = [:]
            zoneExists = false
        }
    }

    /// Un autre compte, une zone vide : la zone existe, sans rien dedans.
    func wipeZone() {
        lock.withLock { zone = [:] }
    }

    func setAccount(_ available: Bool) {
        lock.withLock { hasAccountNow = available }
    }

    func setScript(_ failures: [Scripted]) {
        lock.withLock { script = failures }
    }

    func setRecordLimit(_ limit: Int?) {
        lock.withLock { recordLimit = limit }
    }

    func closeGate() {
        lock.withLock { gateClosed = true }
    }

    func openGate() {
        let toResume: [CheckedContinuation<Void, Never>] = lock.withLock {
            gateClosed = false
            let all = waiters
            waiters = []
            return all
        }
        for waiter in toResume { waiter.resume() }
    }

    /// Ferme la porte de `fetchAll` : la zone est lue à l'appel, puis le résultat attend `openFetchGate()`.
    func closeFetchGate() {
        lock.withLock { fetchGateClosed = true }
    }

    func openFetchGate() {
        let toResume: [CheckedContinuation<Void, Never>] = lock.withLock {
            fetchGateClosed = false
            let all = fetchWaiters
            fetchWaiters = []
            return all
        }
        for waiter in toResume { waiter.resume() }
    }

    /// Ce que `lireSuivi` rend.
    func setDemande(_ lecture: LectureSuivi) {
        lock.withLock { demandeLue = lecture }
    }

    /// `lireSuivi` lève une erreur de réseau tant que c'est vrai.
    func setLectureEchoue(_ echoue: Bool) {
        lock.withLock { lectureEchoue = echoue }
    }

    // MARK: - Ce que les tests lisent

    var lectureCount: Int { lock.withLock { lecturesFaites } }

    var records: [String: StoredRecord] { lock.withLock { zone } }
    var prepareCount: Int { lock.withLock { prepares } }
    var fetchAllCount: Int { lock.withLock { fetches } }
    var applyCount: Int { lock.withLock { applies } }
    var rejectedCount: Int { lock.withLock { rejects } }
    var inFlight: Int { lock.withLock { inFlightNow } }
    /// Le nombre de `fetchAll` suspendus à la porte de lecture.
    var fetchSuspended: Int { lock.withLock { fetchWaiters.count } }
    var maxInFlight: Int { lock.withLock { inFlightMax } }
    var batches: [Batch] { lock.withLock { accepted } }
    var applyTimes: [ContinuousClock.Instant] { lock.withLock { times } }
    /// Les noms créés (absents de la zone au moment de l'écriture), dans l'ordre.
    var creations: [String] { lock.withLock { created } }

    // MARK: - Le protocole

    func lireSuivi() async throws -> LectureSuivi {
        try lock.withLock {
            lecturesFaites += 1
            if lectureEchoue { throw StoreFailure.transient(retryAfter: nil, code: nil) }
            return demandeLue
        }
    }

    func prepare() async throws {
        try lock.withLock {
            prepares += 1
            guard hasAccountNow else { throw StoreFailure.noAccount }
            zoneExists = true
        }
    }

    func fetchAll() async throws -> [StoredRecord] {
        // La zone est lue à l'appel ; derrière la porte, le résultat peut déjà être périmé.
        let snapshot: [StoredRecord] = try lock.withLock {
            fetches += 1
            guard hasAccountNow else { throw StoreFailure.noAccount }
            guard zoneExists else { throw StoreFailure.zoneMissing }
            return zone.values.sorted { $0.name < $1.name }
        }
        await passFetchGate()
        return snapshot
    }

    func apply(saves: [DesiredRecord], deletes: [String], mac: String,
               publishedAt: Date) async throws -> [String: Result<Void, StoreFailure>] {
        let decision: Decision = lock.withLock {
            applies += 1
            times.append(.now)
            let names = saves.map(\.name) + deletes
            if !hasAccountNow { return .fail(.noAccount) }
            if !zoneExists { return .fail(.zoneMissing) }
            if let recordLimit, names.count > recordLimit {
                rejects += 1
                return .fail(.requestTooLarge)
            }
            var onlyFailure: StoreFailure?
            if !script.isEmpty {
                switch script.removeFirst() {
                case .thrown(let failure): return .fail(failure)
                case .forOne(let failure): onlyFailure = failure
                }
            }
            // Le compteur monte ici, avant la porte, et ne redescend qu'après : il couvre toute la section suspendue.
            inFlightNow += 1
            inFlightMax = max(inFlightMax, inFlightNow)
            accepted.append(Batch(saves: saves.map(\.name), deletes: deletes))
            let skipped = onlyFailure == nil ? nil : names.first
            var results: [String: Result<Void, StoreFailure>] = [:]
            for save in saves {
                if let onlyFailure, save.name == skipped {
                    results[save.name] = .failure(onlyFailure)
                    continue
                }
                write(save, mac: mac, publishedAt: publishedAt)
                results[save.name] = .success(())
            }
            for name in deletes {
                if let onlyFailure, name == skipped {
                    results[name] = .failure(onlyFailure)
                    continue
                }
                zone[name] = nil
                results[name] = .success(())
            }
            return .proceed(results)
        }
        switch decision {
        case .fail(let failure):
            throw failure
        case .proceed(let results):
            await passGate()
            lock.withLock { inFlightNow -= 1 }
            return results
        }
    }

    /// Appelé sous verrou.
    private func write(_ save: DesiredRecord, mac: String, publishedAt: Date) {
        let existing = zone[save.name]
        if existing == nil { created.append(save.name) }
        let createdAt = existing?.createdAt ?? publishedAt
        switch save.payload {
        case .feuille(let format, let instantane, _):
            zone[save.name] = StoredRecord(name: save.name, kind: .feuille, mac: mac, publishedAt: publishedAt,
                                           createdAt: createdAt, format: format, instantane: instantane)
        case .attente:
            zone[save.name] = StoredRecord(name: save.name, kind: .attente, mac: mac, publishedAt: nil,
                                           createdAt: createdAt, format: nil, instantane: nil)
        case .alerte:
            zone[save.name] = StoredRecord(name: save.name, kind: .alerte, mac: mac, publishedAt: nil,
                                           createdAt: createdAt, format: nil, instantane: nil)
        }
    }

    private func passGate() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            lock.lock()
            if gateClosed {
                waiters.append(continuation)
                lock.unlock()
            } else {
                lock.unlock()
                continuation.resume()
            }
        }
    }

    private func passFetchGate() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            lock.lock()
            if fetchGateClosed {
                fetchWaiters.append(continuation)
                lock.unlock()
            } else {
                lock.unlock()
                continuation.resume()
            }
        }
    }
}
