import Foundation

/// Les dates des entrées de la frise d'un widget : maintenant, puis chaque instant où le résumé change sans lecture
/// (`ResumeWidget.changements`) dans l'horizon, croissantes et sans doublon.
public enum FriseWidget {
    public static func dates(changements: [Date], maintenant: Date, horizon: TimeInterval = 21_600) -> [Date] {
        let limite = maintenant.addingTimeInterval(horizon)
        let retenues = Set(changements.filter { $0 > maintenant && $0 <= limite })
        return [maintenant] + retenues.sorted()
    }
}
