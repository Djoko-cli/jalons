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

    /// Lit la feuille comme `RoadmapTracker.reload` : depuis le chemin réel de la spec, puis son rattachement.
    public static func read(path: String) -> PublicationSource {
        let spec = URL(fileURLWithPath: canonicalPath(URL(fileURLWithPath: path)))
        let state = RoadmapLoader.load(specURL: spec)
        return PublicationSource(path: path, state: state, place: WaitPlace(specURL: spec, roadmap: state.roadmap),
                                 watchUnavailable: false)
    }
}

/// Tout ce que la publication calcule : les feuilles dans l'ordre du menu, le rattachement des attentes et les avis.
public struct PublicationInput: Sendable, Equatable {
    public var sources: [PublicationSource]
    public var layout: WaitBoard.Layout
    public var sessionsNotices: [String]
    public var sessionsComplete: Bool
    public var now: Date
    /// L'alerte que le Mac veut voir sur l'iPhone ; nil quand aucune. Posée par `AlertesMac`, jamais par `make`.
    public var alerte: AlerteVoulue?

    public init(sources: [PublicationSource], layout: WaitBoard.Layout, sessionsNotices: [String],
                sessionsComplete: Bool, now: Date, alerte: AlerteVoulue? = nil) {
        self.sources = sources
        self.layout = layout
        self.sessionsNotices = sessionsNotices
        self.sessionsComplete = sessionsComplete
        self.now = now
        self.alerte = alerte
    }

    public static func make(sources: [PublicationSource], sessions: SessionsSnapshot, sessionsWatchUnavailable: Bool,
                            now: Date) -> PublicationInput {
        PublicationInput(sources: sources,
                         layout: WaitBoard.assign(sessions.records, to: sources.map { (key: $0.path, place: $0.place) }),
                         sessionsNotices: Presentation.sessionsNotices(problem: sessions.problem,
                                                                       watchUnavailable: sessionsWatchUnavailable),
                         sessionsComplete: sessions.problem == nil, now: now)
    }
}
