import Foundation
import JalonsCore
import JalonsSnapshot

/// Le relevé `-releveICloud` : ce que ce Mac publierait (`instantanes.txt`) et ce que la zone contient (`icloud.txt`),
/// en comptes et en heures. Ni titre, ni question, ni chemin, ni description d'erreur : un instantané illisible se dit
/// par un mot. Il ne publie rien : la zone n'est que lue.
enum ICloudSurvey {
    // MARK: - Les textes (fonction pure)

    static func report(snapshots: [RoadmapSnapshot], desired: [DesiredRecord], stored: [StoredRecord]?,
                       missingReason: String?, mac: String) -> (instantanes: String, icloud: String) {
        (instantanes(snapshots: snapshots, desired: desired, mac: mac),
         icloud(desired: desired, stored: stored, missingReason: missingReason, mac: mac))
    }

    private struct Counts {
        var phases = 0, plans = 0, tasks = 0, steps = 0, waits = 0

        init() {}

        static func sum(_ all: [Counts]) -> Counts {
            var total = Counts()
            for item in all {
                total.phases += item.phases
                total.plans += item.plans
                total.tasks += item.tasks
                total.steps += item.steps
                total.waits += item.waits
            }
            return total
        }

        init(_ snapshot: RoadmapSnapshot) {
            let plans = snapshot.phases.flatMap(\.plans)
            phases = snapshot.phases.count
            self.plans = plans.count
            tasks = plans.flatMap(\.tasks).count
            steps = plans.flatMap(\.tasks).flatMap(\.steps).count
            waits = snapshot.waits.count + plans.reduce(0) { $0 + $1.waits.count }
        }

        var text: String { "\(phases) phases | \(plans) plans | \(tasks) tâches | \(steps) étapes | \(waits) attentes" }
    }

    private static func instantanes(snapshots: [RoadmapSnapshot], desired: [DesiredRecord], mac: String) -> String {
        var lines = ["instantanés que ce Mac publierait"]
                var distinctWaits = Set<String>()
        for snapshot in snapshots {
            let name = RecordNaming.feuille(mac: mac, key: snapshot.key)
            var bytes = (try? snapshot.encoded().count) ?? 0
            if let record = desired.first(where: { $0.name == name }), case .feuille(_, let data, _) = record.payload {
                bytes = data.count
            }
            lines.append("feuille | rang \(snapshot.rank) | \(name) | \(bytes) octets | \(Counts(snapshot).text)")
            let plans = snapshot.phases.flatMap(\.plans)
            for plan in plans {
                let steps = plan.tasks.flatMap(\.steps)
                lines.append("plan | rang \(snapshot.rank) | \(RecordNaming.stableHash(plan.name)) | \(plan.tasks.count) tâches"
                             + " | \(steps.count) étapes | \(steps.filter { $0.state == .done }.count) faites"
                             + " | \(steps.filter { $0.state == .deferred }.count) reportées")
            }
            distinctWaits.formUnion(snapshot.waits.map(\.id))
            distinctWaits.formUnion(plans.flatMap(\.waits).map(\.id))
        }
        let totals = Counts.sum(snapshots.map(Counts.init))
        let incomplete = snapshots.contains { $0.sessions == .incomplete }
        lines.append("fiches des sessions | \(incomplete ? "incomplètes" : "lues")")
        lines.append("totaux | \(snapshots.count) feuilles | \(totals.plans) plans | \(totals.tasks) tâches"
                     + " | \(totals.steps) étapes | \(totals.waits) attentes")
        lines.append("attentes distinctes | \(distinctWaits.count)")
        return lines.joined(separator: "\n") + "\n"
    }

    private static func icloud(desired: [DesiredRecord], stored: [StoredRecord]?, missingReason: String?,
                               mac: String) -> String {
        if let missingReason { return "droits iCloud absents : \(missingReason)\n" }
        guard let stored else { return "lecture de la zone iCloud impossible\n" }
        var lines = ["contenu de la zone iCloud"]
        let ordered = stored.sorted { ($0.kind == .feuille ? 0 : 1, $0.name) < ($1.kind == .feuille ? 0 : 1, $1.name) }
        for record in ordered {
            let owner = record.mac == mac ? "ce Mac" : "autre Mac"
            let head = "\(record.name) | \(owner) | publié \(clock(record.publishedAt)) | créé \(clock(record.createdAt))"
            switch record.kind {
            case .feuille:
                let format = record.format.map(String.init) ?? "-"
                lines.append("Feuille | \(head) | format \(format) | \(record.instantane?.count ?? 0) octets | "
                             + decoded(record))
            case .attente:
                lines.append("Attente | \(head) | format \(record.format.map(String.init) ?? "-") | octets -")
            case .alerte:
                lines.append("Alerte | \(head) | format - | octets -")
            case nil:
                lines.append("Autre | \(head) | format \(record.format.map(String.init) ?? "-") | octets -")
            }
        }
        for kind in [RecordKind.feuille, .attente, .alerte] {
            let label = kind == .feuille ? "feuilles" : kind == .attente ? "attentes" : "alertes"
            let here = Set(desired.filter { $0.kind == kind }.map(\.name))
            let there = Set(stored.filter { $0.kind == kind && $0.mac == mac }.map(\.name))
            let missing = here.subtracting(there).sorted()
            let extra = there.subtracting(here).sorted()
            lines.append("comparaison \(label) | calculées \(here.count) | dans iCloud \(there.count)"
                         + " | manquantes \(missing.count) | en trop \(extra.count)")
            lines += missing.map { "manquante | \($0)" }
            lines += extra.map { "en trop | \($0)" }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Les comptes de l'instantané décodé, ou un mot : jamais la description de l'erreur, qui peut citer une valeur.
    private static func decoded(_ record: StoredRecord) -> String {
        guard let data = record.instantane else { return "sans instantané" }
        switch RoadmapSnapshot.decode(data, recordFormat: record.format ?? RoadmapSnapshot.currentFormat) {
        case .success(let snapshot): return Counts(snapshot).text
        case .failure(.newerFormat): return "format plus récent"
        case .failure(.unreadable): return "instantané illisible"
        }
    }

    private static func clock(_ date: Date?) -> String {
        guard let date else { return "-" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: date)
    }

    // MARK: - Le relevé réel

    /// Écrit `instantanes.txt` et `icloud.txt` dans `directory`. Rend 0 en réussite, 1 si les droits manquent ou si la
    /// lecture échoue. Ne passe jamais par l'acteur principal.
    static func write(to directory: String, reglages: UserDefaults = .standard) async -> Int32 {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        guard let mac = MacIdentity.current() else {
            return save("identité du Mac illisible\n", "identité du Mac illisible\n", to: directory, code: 1)
        }
        let followed = AppModel.storedFollowed(in: reglages)
        let sources = followed.menuOrder.map { PublicationSource.read(path: $0) }
        var scanner = SessionsScanner(directory: AppModel.defaultSessionsDirectory,
                                      briefs: SessionBriefs(directory: AppModel.defaultTranscriptsDirectory),
                                      agents: SessionAgents(directory: AppModel.defaultTranscriptsDirectory))
        var input = PublicationInput.make(sources: sources, sessions: scanner.scan(), sessionsWatchUnavailable: false,
                                          now: Date())
        // L'alerte que ce Mac veut est celle que ses réglages ont rangée : le relevé ne la recalcule pas.
        input.alerte = AlertesMac.memoireRangee(dans: reglages).courante
        let desired: [DesiredRecord]
        do { desired = try PublicationPlanner.desired(input, home: home, mac: mac) } catch {
            return save("calcul des instantanés impossible\n", "calcul des instantanés impossible\n", to: directory, code: 1)
        }
        let missing = ICloudEntitlements.missingReason()
        var stored: [StoredRecord]?
        var cause: String?
        if missing == nil {
            do {
                stored = try await CloudKitStore().fetchAll()
            } catch StoreFailure.zoneMissing {
                stored = []
            } catch let failure as StoreFailure {
                cause = word(for: failure)
            } catch {
                cause = "erreur inattendue"
            }
        }
        let report = report(snapshots: SnapshotBuilder.roadmaps(input, home: home), desired: desired, stored: stored,
                            missingReason: missing, mac: mac)
        let code: Int32 = missing == nil && stored != nil ? 0 : 1
        return save(report.instantanes, report.icloud + (cause.map { "cause : \($0)\n" } ?? ""), to: directory, code: code)
    }

    private static func word(for failure: StoreFailure) -> String {
        switch failure {
        case .zoneMissing: "zone absente"
        case .zoneDeletedByUser: "zone effacée par l'utilisateur"
        case .noAccount: "pas de compte iCloud"
        case .requestTooLarge: "requête trop grande"
        case .transient: "iCloud momentanément injoignable"
        case .permanent(let code): code
        }
    }

    private static func save(_ counts: String, _ cloud: String, to directory: String, code: Int32) -> Int32 {
        let folder = URL(fileURLWithPath: directory, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data(counts.utf8).write(to: folder.appendingPathComponent("instantanes.txt"), options: .atomic)
            try Data(cloud.utf8).write(to: folder.appendingPathComponent("icloud.txt"), options: .atomic)
        } catch {
            return 1
        }
        return code
    }
}
