import AppKit
import JalonsCore
import SwiftUI

@main
struct JalonsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model: AppModel

    init() {
        // Le relevé iCloud passe avant tout : ni modèle, ni fenêtre. `write(to:)` ne repasse jamais par l'acteur principal.
        if let directory = LaunchOptions.current.releveICloud {
            let outcome = SurveyOutcome()
            let reglages = LaunchOptions.current.reglages
            let done = DispatchSemaphore(value: 0)
            Task.detached {
                outcome.code = await ICloudSurvey.write(to: directory, reglages: reglages)
                done.signal()
            }
            done.wait()
            exit(outcome.code)
        }
        let model = AppModel(options: LaunchOptions.current)
        model.start()
        let publication = PublicationSetup.make(model: model, options: LaunchOptions.current, reglages: model.options.reglages)
        model.publisher = publication.publisher
        model.publicationOffLine = publication.offLine
        model.suiviEnDirect = publication.suivi
        model.alertes = publication.alertes
        SpecInbox.shared.connect(to: model)
        _model = State(initialValue: model)
    }

    var body: some Scene {
        MenuBarExtra {
            MenuContent().environment(model)
        } label: {
            MenuBarLabel().environment(model)
        }
        .menuBarExtraStyle(.menu)
    }
}

/// Le code de sortie du relevé, rendu par la tâche détachée au fil principal qui l'attend.
private final class SurveyOutcome: @unchecked Sendable {
    var code: Int32 = 1
}

/// L'icône de la barre des menus : l'anneau de l'avancement global et « Phase 2 · 37 % ».
struct MenuBarLabel: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Image(nsImage: MenuBarIcon.image(for: model.primaryState, waitingSessions: model.waitingSessionCount,
                                         sessionsWarning: model.sessionsWarning))
            .accessibilityLabel(Presentation.accessibilityLabel(model.primaryState,
                                                                waitingSessions: model.waitingSessionCount,
                                                                sessionsWarning: model.sessionsWarning))
    }
}
