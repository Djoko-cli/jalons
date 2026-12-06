import Foundation
import Observation

public enum RaisonLecture: String, Sendable { case lancement, premierPlan, notification }
public enum ResultatLecture: Sendable, Equatable { case changee, inchangee, echec }

@MainActor @Observable public final class ModeleZone {
    public private(set) var liste: Liste
    public private(set) var lien: Lien
    @ObservationIgnored public var surPublication: ((Liste) -> Void)?

    public init(source: any SourceZone, fichierCache: URL?, journal: @escaping @Sendable (String, String) -> Void,
                horloge: @escaping @Sendable () -> Date = { Date() }, fuseau: TimeZone = .current) {
        lien = .jamaisLu
        liste = Lecture.liste(EtatZone(), lien: .jamaisLu, maintenant: horloge(), fuseau: fuseau)
    }

    public func demarrer() async {}

    public func rafraichir(_ raison: RaisonLecture) async -> ResultatLecture { .echec }

    public func recalculer() {}

    public var etat: EtatZone { EtatZone() }
    var jetonCourant: Data? { nil }
    var passagersEnAttente: Int { 0 }
}
