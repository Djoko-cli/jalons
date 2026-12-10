import AppKit
import CoreGraphics
import JalonsCore
import Observation

/// La présence de Djoko devant le Mac, lue comme macstatusd : l'inactivité du système et le verrou de la session.
@MainActor @Observable
final class PresenceMac {
    private(set) var presence: Presence = .devant

    init(inactivite: @escaping () -> TimeInterval, verrouillee: @escaping () -> Bool,
         notifications: NotificationCenter = DistributedNotificationCenter.default(),
         horloge: @escaping () -> Date = Date.init, intervalle: Duration = .seconds(5)) {}

    func start() {}
    func stop() {}
    func relever() {}

    nonisolated static func inactiviteSysteme() -> TimeInterval { 0 }
    nonisolated static func sessionVerrouillee() -> Bool { false }
    /// La clé de verrou lue dans le dictionnaire de la session (`CGSessionCopyCurrentDictionary`).
    nonisolated static func verrouillee(dans dictionnaire: [String: Any]?) -> Bool { false }
}
