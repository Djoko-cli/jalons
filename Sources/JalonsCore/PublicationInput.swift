import Foundation

/// Une feuille suivie, lue pour la publication.
public struct PublicationSource: Sendable, Equatable {
    public var path: String
    public var state: RoadmapState
    public var place: WaitPlace
    public var watchUnavailable: Bool

    public init(path: String, state: RoadmapState, place: WaitPlace, watchUnavailable: Bool) {
        self.path = path
        self.state = state
        self.place = place
        self.watchUnavailable = watchUnavailable
    }

    public static func read(path: String) -> PublicationSource {
        PublicationSource(path: path, state: .failed(.noSpecChosen),
                          place: WaitPlace(repository: "", copyRoots: [], plansByCopy: [:]), watchUnavailable: false)
    }
}

/// Tout ce que la publication calcule : les feuilles dans l'ordre du menu, le rattachement des attentes et les avis.
public struct PublicationInput: Sendable, Equatable {
    public var sources: [PublicationSource]
    public var layout: WaitBoard.Layout
    public var sessionsNotices: [String]
    public var sessionsComplete: Bool
    public var now: Date

    public init(sources: [PublicationSource], layout: WaitBoard.Layout, sessionsNotices: [String],
                sessionsComplete: Bool, now: Date) {
        self.sources = sources
        self.layout = layout
        self.sessionsNotices = sessionsNotices
        self.sessionsComplete = sessionsComplete
        self.now = now
    }

    public static func make(sources: [PublicationSource], sessions: SessionsSnapshot, sessionsWatchUnavailable: Bool,
                            now: Date) -> PublicationInput {
        PublicationInput(sources: [], layout: WaitBoard.Layout(waits: [:], pointers: [:]), sessionsNotices: [],
                         sessionsComplete: false, now: now)
    }
}
