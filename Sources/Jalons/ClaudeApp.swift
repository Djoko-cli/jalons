import AppKit

/// L'app Claude, où Djoko répond aux sessions qui l'attendent : un clic sur une attente l'ouvre. Le chemin d'une session
/// précise n'est pas connu (spec, Risques) : l'app s'ouvre où elle en était.
enum ClaudeApp {
    /// Vérifié le 03/12/2026 (`osascript -e 'id of app "Claude"'`).
    static let bundleIdentifier = "com.anthropic.claudefordesktop"

    @MainActor
    static func open() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            NSSound.beep()
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }
}
