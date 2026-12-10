import Foundation
import JalonsSnapshot

/// Le genre d'un enregistrement publié.
public enum RecordKind: String, Sendable { case feuille, attente, alerte }

/// Un enregistrement que ce Mac veut voir dans iCloud.
public struct DesiredRecord: Sendable, Equatable {
    public enum Payload: Sendable, Equatable {
        /// `specName` sert au menu, jamais à l'enregistrement.
        case feuille(format: Int, instantane: Data, specName: String)
        case attente(feuille: String, titreFeuille: String, question: String, depuis: Date)
        /// Le nom de l'enregistrement est `AlerteVoulue.nom` ; le champ `mac` est posé par le magasin.
        case alerte(AlerteVoulue)
    }

    public var name: String
    public var payload: Payload
    public var digest: Data

    public init(name: String, payload: Payload, digest: Data) {
        self.name = name
        self.payload = payload
        self.digest = digest
    }

    public var kind: RecordKind {
        switch payload {
        case .feuille: .feuille
        case .attente: .attente
        case .alerte: .alerte
        }
    }
}

/// Ce que le Mac sait de ses propres enregistrements. `digest` vaut nil quand il vient de la relecture de la zone.
public struct MirrorEntry: Sendable, Equatable {
    public var kind: RecordKind
    public var digest: Data?
    public var publishedAt: Date?

    public init(kind: RecordKind, digest: Data?, publishedAt: Date?) {
        self.kind = kind
        self.digest = digest
        self.publishedAt = publishedAt
    }
}

public struct TooLargeFeuille: Sendable, Equatable {
    public var name: String
    public var specName: String
    public var bytes: Int

    public init(name: String, specName: String, bytes: Int) {
        self.name = name
        self.specName = specName
        self.bytes = bytes
    }
}

/// Ce qu'il faut écrire et effacer, avec des noms triés.
public struct PublicationPlan: Sendable, Equatable {
    public var saves: [DesiredRecord]
    public var deletes: [String]
    public var tooLarge: [TooLargeFeuille]
    public var keptWaits: [String]

    public init(saves: [DesiredRecord], deletes: [String], tooLarge: [TooLargeFeuille], keptWaits: [String]) {
        self.saves = saves
        self.deletes = deletes
        self.tooLarge = tooLarge
        self.keptWaits = keptWaits
    }
}

public enum PublicationPlanner {
    /// Sans changement d'état, une feuille est réécrite toutes les 20 minutes (D1).
    public static let heartbeat: TimeInterval = 1200
    public static let sizeLimit = 800_000

    /// Ce que ce Mac veut publier : une feuille par source, une attente par attente, l'alerte voulue, triés par nom.
    /// Le `digest` d'une feuille est l'instantané encodé avec `computedAt` à la date 0 ; celui d'une attente, ses
    /// quatre champs encodés ; celui d'une alerte, ses sept champs. Le champ `mac` et l'heure de publication sont
    /// posés par le magasin.
    public static func desired(_ input: PublicationInput, home: String, mac: String) throws -> [DesiredRecord] {
        var records: [DesiredRecord] = []
        for snapshot in SnapshotBuilder.roadmaps(input, home: home) {
            var timeless = snapshot
            timeless.computedAt = Date(timeIntervalSince1970: 0)
            records.append(DesiredRecord(
                name: RecordNaming.feuille(mac: mac, key: snapshot.key),
                payload: .feuille(format: snapshot.format, instantane: try snapshot.encoded(), specName: snapshot.specName),
                digest: try timeless.encoded()))
        }
        for wait in SnapshotBuilder.waits(input, home: home) {
            let feuille = RecordNaming.feuille(mac: mac, key: wait.homeKey)
            let fields = WaitFields(feuille: feuille, titreFeuille: wait.homeTitle, question: wait.detail, depuis: wait.since)
            records.append(DesiredRecord(
                name: wait.id,
                payload: .attente(feuille: feuille, titreFeuille: wait.homeTitle, question: wait.detail, depuis: wait.since),
                digest: try encode(fields)))
        }
        if let alerte = input.alerte {
            records.append(DesiredRecord(name: alerte.nom, payload: .alerte(alerte), digest: try encode(alerte)))
        }
        return records.sorted { $0.name < $1.name }
    }

    /// Ce qu'il faut écrire et effacer. Une feuille trop grosse n'est ni écrite ni effacée : la version d'avant reste.
    /// Une attente n'est jamais réécrite par le battement, et jamais effacée quand les fiches sont incomplètes ; une
    /// alerte non plus, et elle n'est écrite qu'une fois (création = notification).
    public static func plan(desired: [DesiredRecord], mirror: [String: MirrorEntry], sessionsComplete: Bool,
                            now: Date) -> PublicationPlan {
        var saves: [DesiredRecord] = []
        var tooLarge: [TooLargeFeuille] = []
        for record in desired {
            if case .feuille(_, let instantane, let specName) = record.payload, instantane.count > sizeLimit {
                tooLarge.append(TooLargeFeuille(name: record.name, specName: specName, bytes: instantane.count))
                continue
            }
            if needsSave(record, known: mirror[record.name], now: now) { saves.append(record) }
        }
        let wanted = Set(desired.map(\.name))
        var deletes: [String] = []
        var keptWaits: [String] = []
        for (name, entry) in mirror where !wanted.contains(name) {
            if entry.kind == .attente || entry.kind == .alerte, !sessionsComplete { keptWaits.append(name) } else { deletes.append(name) }
        }
        return PublicationPlan(saves: saves.sorted { $0.name < $1.name }, deletes: deletes.sorted(),
                               tooLarge: tooLarge.sorted { $0.name < $1.name }, keptWaits: keptWaits.sorted())
    }

    private static func needsSave(_ record: DesiredRecord, known: MirrorEntry?, now: Date) -> Bool {
        // Une alerte est créée une fois : lue dans la zone après un redémarrage, elle est déjà celle que l'iPhone a reçue.
        if record.kind == .alerte, known != nil { return false }
        guard let known, let digest = known.digest, digest == record.digest else { return true }
        guard record.kind == .feuille else { return false }
        guard let publishedAt = known.publishedAt else { return true }
        // Une date de publication future (horloge avancée puis recalée) ne bloque pas le battement : on réécrit.
        let age = now.timeIntervalSince(publishedAt)
        return age < 0 || age >= heartbeat
    }

    private struct WaitFields: Encodable {
        var feuille: String
        var titreFeuille: String
        var question: String
        var depuis: Date
    }

    private static func encode<Fields: Encodable>(_ fields: Fields) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(fields)
    }
}
