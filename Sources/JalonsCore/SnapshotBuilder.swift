import Foundation
import JalonsSnapshot

/// Une attente à publier : un enregistrement `Attente`.
public struct WaitEntry: Sendable, Equatable {
    public var id: String
    public var homeKey: String
    public var homeTitle: String
    public var kind: WaitKind
    public var detail: String
    public var since: Date

    public init(id: String, homeKey: String, homeTitle: String, kind: WaitKind, detail: String, since: Date) {
        self.id = id
        self.homeKey = homeKey
        self.homeTitle = homeTitle
        self.kind = kind
        self.detail = detail
        self.since = since
    }
}

public enum SnapshotBuilder {
    public static func roadmaps(_ input: PublicationInput, home: String) -> [RoadmapSnapshot] { [] }
    public static func waits(_ input: PublicationInput, home: String) -> [WaitEntry] { [] }
    public static func relativeKey(_ path: String, home: String) -> String { "" }
}
