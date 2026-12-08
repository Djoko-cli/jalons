import Foundation
import JalonsCore
import Observation

/// La lecture des fiches, faite hors du fil principal ; chaque lecture porte son rang, pour qu'une lecture plus ancienne
/// ne remplace jamais une plus récente.
private actor SessionsReader {
    private var scanner: SessionsScanner
    private var count = 0

    init(directory: URL, transcripts: URL?) {
        scanner = SessionsScanner(directory: directory, briefs: transcripts.map { SessionBriefs(directory: $0) },
                                  agents: transcripts.map { SessionAgents(directory: $0) })
    }

    func scan() -> (rank: Int, snapshot: SessionsSnapshot) {
        count += 1
        return (count, scanner.scan())
    }
}

/// La lecture des fiches de session de l'app Claude, tenue à jour : surveillance FSEvents du dossier, comme les plans
/// (`FileWatcher`), relecture hors du fil principal, et relecture régulière qui fait aussi avancer l'âge des attentes.
/// Une fiche illisible (l'app Claude peut être en train de l'écrire) n'est signalée que si elle le reste une seconde.
@MainActor @Observable
final class SessionsMonitor {
    /// La dernière lecture publiée ; nil tant que la première n'est pas faite.
    private(set) var snapshot: SessionsSnapshot?
    /// L'heure, avancée à chaque relecture régulière : l'âge des attentes vieillit sans événement de fichier.
    private(set) var now = Date()
    /// La surveillance n'a pas pu démarrer : la relecture régulière la remplace.
    private(set) var watchUnavailable = false

    let directory: URL
    /// Le dossier des transcriptions de Claude Code, où se lisent le brief des sessions et leurs agents en tâche de fond ;
    /// nil : aucune transcription n'est lue.
    let transcripts: URL?
    /// Le délai avant de signaler une fiche illisible.
    static let unreadableGrace: TimeInterval = 1

    @ObservationIgnored private let reader: SessionsReader
    @ObservationIgnored private let noWatch: Bool
    @ObservationIgnored private let clockInterval: Duration
    @ObservationIgnored private var watcher: FileWatcher?
    @ObservationIgnored private var clock: Task<Void, Never>?
    @ObservationIgnored private var retry: Task<Void, Never>?
    @ObservationIgnored private var scanPending = false
    @ObservationIgnored private var appliedRank = 0
    /// Les fiches vues illisibles, et depuis quand.
    @ObservationIgnored private var unreadableSince: [String: Date] = [:]
    @ObservationIgnored private var isStopped = false

    /// `transcripts` : le dossier où se lisent le brief des sessions (`SessionBriefs`) et leurs agents en tâche de fond
    /// (`SessionAgents`), nil pour n'en lire aucun. `noWatch` : une seule lecture, au démarrage (mise au point).
    /// `clockInterval` : le pas de la relecture régulière.
    init(directory: URL, transcripts: URL? = nil, noWatch: Bool, clockInterval: Duration = .seconds(60)) {
        self.directory = directory
        self.transcripts = transcripts
        self.noWatch = noWatch
        self.clockInterval = clockInterval
        reader = SessionsReader(directory: directory, transcripts: transcripts)
    }

    func start() {
        Task { await scanNow() }
        guard !noWatch else { return }
        let watcher = FileWatcher(paths: [canonicalPath(directory)], accepts: { path in
            let name = (path as NSString).lastPathComponent
            return name.hasPrefix("local_") && name.hasSuffix(".json")
        }, handler: { [weak self] in
            Task { @MainActor in self?.requestScan() }
        })
        if watcher.start() {
            self.watcher = watcher
        } else {
            watchUnavailable = true
        }
        let interval = clockInterval
        clock = Task { @MainActor [weak self] in
            while true {
                do { try await Task.sleep(for: interval) } catch { return }
                guard let self, !self.isStopped else { return }
                now = Date()
                requestScan()
            }
        }
    }

    /// Arrête la surveillance, la relecture régulière et la relecture d'une fiche illisible.
    func stop() {
        isStopped = true
        watcher?.stop()
        watcher = nil
        clock?.cancel()
        clock = nil
        retry?.cancel()
        retry = nil
    }

    /// Les événements arrivent par rafales : la première programme une lecture, les suivantes s'y joignent.
    func requestScan() {
        guard !scanPending, !isStopped else { return }
        scanPending = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard let self else { return }
            scanPending = false
            await scanNow()
        }
    }

    /// Vrai si une lecture de ce rang est plus récente que la dernière publiée (et la retient).
    func takesReading(ranked rank: Int) -> Bool {
        guard rank > appliedRank else { return false }
        appliedRank = rank
        return true
    }

    /// Une lecture tout de suite, publiée si aucune lecture plus récente ne l'a déjà été.
    func scanNow() async {
        let (rank, fresh) = await reader.scan()
        guard !isStopped, takesReading(ranked: rank) else { return }
        apply(fresh, at: Date())
    }

    /// Publie une lecture. Une fiche illisible depuis moins de `unreadableGrace` est tue, et une relecture programmée :
    /// si l'app Claude l'écrivait, la relecture la trouve lisible ; sinon elle est signalée.
    func apply(_ fresh: SessionsSnapshot, at date: Date) {
        var shown = fresh
        guard case .files(let problems) = fresh.problem else {
            unreadableSince = [:]
            snapshot = shown
            return
        }
        let unreadable = Set(problems.compactMap { problem -> String? in
            if case .unreadable = problem.error { return problem.file }
            return nil
        })
        unreadableSince = unreadableSince.filter { unreadable.contains($0.key) }
        var kept: [SessionFileProblem] = []
        var held = false
        for problem in problems {
            guard case .unreadable = problem.error else {
                kept.append(problem)
                continue
            }
            let since = unreadableSince[problem.file] ?? date
            unreadableSince[problem.file] = since
            if date.timeIntervalSince(since) >= Self.unreadableGrace {
                kept.append(problem)
            } else {
                held = true
            }
        }
        shown.problem = kept.isEmpty ? nil : .files(kept)
        snapshot = shown
        if held { scheduleRetry() }
    }

    private func scheduleRetry() {
        guard retry == nil, !isStopped else { return }
        retry = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Self.unreadableGrace + 0.1))
            guard let self, !Task.isCancelled else { return }
            retry = nil
            await scanNow()
        }
    }
}
