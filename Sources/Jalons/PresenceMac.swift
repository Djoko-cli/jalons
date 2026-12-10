import AppKit
import CoreGraphics
import JalonsCore
import Observation

/// La présence de Djoko devant le Mac, lue comme macstatusd : l'inactivité du système (secondes depuis la dernière
/// entrée) et le verrou de la session. Jamais le contenu de l'écran, jamais une frappe.
///
/// - Le verrou et le déverrouillage arrivent par les notifications distribuées `com.apple.screenIsLocked` et
///   `com.apple.screenIsUnlocked` : la présence change à l'instant.
/// - L'inactivité n'a pas de notification : un relevé toutes les `intervalle` (5 s), donc un retard d'au plus 5 s sur
///   le seuil de 300 s.
@MainActor @Observable
final class PresenceMac {
    private(set) var presence: Presence

    @ObservationIgnored private let inactivite: () -> TimeInterval
    @ObservationIgnored private let verrouillee: () -> Bool
    @ObservationIgnored private let notifications: NotificationCenter
    @ObservationIgnored private let intervalle: Duration
    @ObservationIgnored private var observateurs: [NSObjectProtocol] = []
    @ObservationIgnored private var releve: Task<Void, Never>?

    static let notificationVerrouillee = Notification.Name("com.apple.screenIsLocked")
    static let notificationDeverrouillee = Notification.Name("com.apple.screenIsUnlocked")
    /// La clé du dictionnaire de la session : présente seulement quand la session est verrouillée (mesuré à la Tâche 1).
    nonisolated static let cleVerrou = "CGSSessionScreenIsLocked"

    /// `horloge` n'est pas lue : la présence ne date pas ses changements. Elle reste dans la signature, avec celle de
    /// `AlertesMac`, pour qu'un test règle les deux à la même heure.
    init(inactivite: @escaping () -> TimeInterval, verrouillee: @escaping () -> Bool,
         notifications: NotificationCenter = DistributedNotificationCenter.default(),
         horloge: @escaping () -> Date = Date.init, intervalle: Duration = .seconds(5)) {
        self.inactivite = inactivite
        self.verrouillee = verrouillee
        self.notifications = notifications
        self.intervalle = intervalle
        presence = Presence.evaluer(inactivite: inactivite(), verrouillee: verrouillee())
    }

    func start() {
        guard releve == nil else { return }
        relever()
        for name in [Self.notificationVerrouillee, Self.notificationDeverrouillee] {
            observateurs.append(notifications.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.relever() }
            })
        }
        let pas = intervalle
        releve = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: pas) } catch { return }
                guard let self else { return }
                relever()
            }
        }
    }

    func stop() {
        releve?.cancel()
        releve = nil
        observateurs.forEach { notifications.removeObserver($0) }
        observateurs = []
    }

    /// Relit l'inactivité et le verrou, et en tire la présence.
    func relever() {
        let nouvelle = Presence.evaluer(inactivite: inactivite(), verrouillee: verrouillee())
        if nouvelle != presence { presence = nouvelle }
    }

    // MARK: - Les lectures du système

    /// Les secondes depuis la dernière entrée (clavier, souris, trackpad) de la session.
    nonisolated static func inactiviteSysteme() -> TimeInterval {
        guard let tout = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: tout)
    }

    nonisolated static func sessionVerrouillee() -> Bool {
        verrouillee(dans: CGSessionCopyCurrentDictionary() as? [String: Any])
    }

    /// La session est verrouillée quand son dictionnaire porte la clé de verrou, sauf valeur fausse.
    nonisolated static func verrouillee(dans dictionnaire: [String: Any]?) -> Bool {
        guard let valeur = dictionnaire?[cleVerrou] else { return false }
        return (valeur as? NSNumber)?.boolValue ?? true
    }
}
