import Foundation
import JalonsSnapshot

/// Le genre d'un enregistrement publié.
public enum RecordKind: String, Sendable { case feuille, attente }

/// Un enregistrement que ce Mac veut voir dans iCloud.
public struct DesiredRecord: Sendable, Equatable {
    public enum Payload: Sendable, Equatable {
        /// `specName` sert au menu, jamais à l'enregistrement.
        case feuille(format: Int, instantane: Data, specName: String)
        case attente(feuille: String, titreFeuille: String, question: String, depuis: Date)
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

    public static func desired(_ input: PublicationInput, home: String, mac: String) throws -> [DesiredRecord] {
        []
    }

    public static func plan(desired: [DesiredRecord], mirror: [String: MirrorEntry], sessionsComplete: Bool,
                            now: Date) -> PublicationPlan {
        PublicationPlan(saves: desired.filter { mirror[$0.name]?.digest == $0.digest }, deletes: [], tooLarge: [],
                        keptWaits: [])
    }
}
