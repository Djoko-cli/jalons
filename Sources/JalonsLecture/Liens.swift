import Foundation

/// Les liens `jalons://feuille/<nom d'enregistrement>[?source=<origine>]` : une frise à ouvrir.
public enum Liens {
    public static func feuille(_ url: URL) -> String? {
        guard url.scheme == "jalons", url.host() == "feuille" else { return nil }
        let morceaux = url.pathComponents.filter { $0 != "/" }
        return morceaux.count == 1 ? morceaux[0] : nil
    }

    /// La valeur de `source` dans la requête.
    public static func source(_ url: URL) -> String? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "source" }?.value
    }
}
