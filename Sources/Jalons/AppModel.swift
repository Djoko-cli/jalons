import AppKit
import JalonsCore
import Observation
import ServiceManagement
import UniformTypeIdentifiers

/// L'état de l'app : les feuilles de route suivies (chacune avec sa frise), la principale, et l'ouverture à la connexion.
@MainActor @Observable
final class AppModel {
    private(set) var trackers: [RoadmapTracker] = []
    private(set) var followed = FollowedRoadmaps()
    private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled
    private(set) var launchAtLoginNote: String?

    let options: LaunchOptions
    /// La position du pointeur, lue au placement d'une frise neuve : une seule source, remplacée dans les tests.
    @ObservationIgnored var mouseLocation: () -> CGPoint = { NSEvent.mouseLocation }
    /// Les fiches de session de l'app Claude : les attentes de Djoko.
    let sessions: SessionsMonitor
    @ObservationIgnored private let defaults: UserDefaults
    /// L'éditeur iCloud, quand la publication tourne ici.
    var publisher: ICloudPublisher?
    /// Pourquoi la publication n'a pas démarré ; nil quand elle tourne.
    var publicationOffLine: String?
    /// La ligne iCloud du menu ; nil quand tout va bien.
    var publicationLine: String? { publisher?.menuLine ?? publicationOffLine }
    /// Le suivi en direct de l'Activité, quand la publication tourne ici.
    var suiviEnDirect: SuiviEnDirect?
    /// Les alertes du Mac (présence, règle, mémoire), quand la publication tourne ici.
    var alertes: AlertesMac?
    /// La ligne « Activité en direct : … » du menu ; nil quand rien n'empêche l'envoi.
    var activiteLine: String? { suiviEnDirect?.menuLine }

    nonisolated static let followedKey = "feuillesDeRoute"
    /// Les réglages d'avant les frises multiples : repris une fois, puis laissés tels quels.
    nonisolated static let legacySpecPathKey = "cheminFeuilleDeRoute"
    nonisolated static let legacyPanelVisibleKey = "friseVisible"
    static let legacyFrameName = "JalonsFrise"

    init(options: LaunchOptions) {
        self.options = options
        defaults = options.reglages
        let directory = options.sessionsDirectory.map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? Self.defaultSessionsDirectory
        sessions = SessionsMonitor(directory: directory, transcripts: Self.transcriptsDirectory(for: options),
                                   noWatch: options.noWatch)
    }

    /// Le dossier des transcriptions : celui de `-transcriptsDir`, sinon celui de Claude Code ; aucun pour des fiches
    /// inventées (`-sessionsDir` seul), dont les conversations n'existent pas dans les vraies transcriptions.
    nonisolated static func transcriptsDirectory(for options: LaunchOptions) -> URL? {
        if let path = options.transcriptsDirectory { return URL(fileURLWithPath: path, isDirectory: true) }
        return options.sessionsDirectory == nil ? defaultTranscriptsDirectory : nil
    }

    nonisolated static var defaultTranscriptsDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/projects", isDirectory: true)
    }

    /// Les attentes de chaque feuille suivie, par chemin suivi (voir `WaitBoard`) ; aucune avant la première lecture.
    var waitsByRoadmap: [String: [Wait]] { waitLayout.waits }

    /// Les attentes et les renvois de chaque feuille ; les feuilles dans l'ordre du menu, la principale d'abord.
    var waitLayout: WaitBoard.Layout {
        guard let records = sessions.snapshot?.records else { return WaitBoard.Layout(waits: [:], pointers: [:]) }
        return WaitBoard.assign(records, to: orderedTrackers.map { (key: $0.path, place: $0.waitPlace) })
    }

    /// Les feuilles suivies dans l'ordre du menu : la principale d'abord.
    var orderedTrackers: [RoadmapTracker] {
        followed.menuOrder.compactMap { path in trackers.first { $0.path == path } }
    }

    func waits(for tracker: RoadmapTracker) -> [Wait] { waitsByRoadmap[tracker.path] ?? [] }

    /// Le renvoi d'une frise vers celle du même dépôt qui porte ses attentes sans plan précis.
    struct WaitPointerLine: Equatable {
        var text: String
        var glyph: WaitGlyph
        var count: Int
        var homeTitle: String
        var homePath: String
    }

    func waitPointer(for tracker: RoadmapTracker) -> WaitPointerLine? {
        guard let pointer = waitLayout.pointers[tracker.path], !pointer.waits.isEmpty,
              let home = trackers.first(where: { $0.path == pointer.homeKey }) else { return nil }
        let title = home.state.roadmap?.title ?? home.specURL.lastPathComponent
        return WaitPointerLine(text: Presentation.waitPointerText(count: pointer.waits.count, homeTitle: title),
                               glyph: Presentation.waitGlyph(pointer.waits) ?? .hand, count: pointer.waits.count,
                               homeTitle: title, homePath: home.path)
    }

    /// Le nombre de sessions qui attendent Djoko, toutes feuilles confondues.
    var waitingSessionCount: Int { Set(waitsByRoadmap.values.flatMap { $0.map(\.sessionID) }).count }

    /// L'avertissement d'une lecture incomplète des fiches ; nil quand elle est complète, ou pas encore faite.
    var sessionsWarning: String? { sessions.snapshot?.problem.map(Presentation.sessionsWarning) }

    /// Les avis de la lecture des fiches, en pied de frise et dans le menu.
    var sessionsNotices: [String] {
        Presentation.sessionsNotices(problem: sessions.snapshot?.problem, watchUnavailable: sessions.watchUnavailable)
    }

    /// Ce que la publication iCloud calcule ; nil tant que la première lecture des fiches n'est pas faite.
    var publicationInput: PublicationInput? {
        guard let snapshot = sessions.snapshot else { return nil }
        let sources = orderedTrackers.map {
            PublicationSource(path: $0.path, state: $0.state, place: $0.waitPlace, watchUnavailable: $0.watchUnavailable)
        }
        return PublicationInput.make(sources: sources, sessions: snapshot,
                                     sessionsWatchUnavailable: sessions.watchUnavailable, now: sessions.now)
    }

    /// Une ligne de la section « En attente de vous » du menu.
    struct MenuWait: Identifiable {
        var id: String
        var title: String
        var detail: String?
        var glyph: WaitGlyph
        var since: Date
    }

    /// Les sessions qui attendent, une ligne chacune, de la plus ancienne à la plus récente. Une session rattachée à
    /// plusieurs feuilles (les en-têtes des feuilles d'un même dépôt) est nommée par son plan précis s'il y en a un,
    /// sinon par la première feuille, la principale d'abord.
    var menuWaits: [MenuWait] {
        let board = waitsByRoadmap
        let ordered = orderedTrackers
        var seen = Set<String>()
        var lines: [MenuWait] = []
        for precise in [true, false] {
            for tracker in ordered {
                let roadmap = tracker.state.roadmap
                let title = roadmap?.title ?? tracker.specURL.lastPathComponent
                for wait in board[tracker.path] ?? [] where (wait.plan != nil) == precise {
                    guard seen.insert(wait.sessionID).inserted else { continue }
                    let phase = wait.plan.flatMap { roadmap?.phaseNumber(containing: $0) }
                    lines.append(MenuWait(id: wait.sessionID,
                                          title: Presentation.waitMenuTitle(wait, roadmapTitle: title, phase: phase,
                                                                            now: sessions.now),
                                          detail: Presentation.waitMenuDetail(wait),
                                          glyph: Presentation.waitGlyph([wait]) ?? .hand, since: wait.since))
                }
            }
        }
        return lines.sorted { ($0.since, $0.id) < ($1.since, $1.id) }
    }

    /// `-specPath` suit cette seule spec, et une capture de mise au point ne doit rien changer : ni l'un ni l'autre
    /// n'enregistre la liste suivie.
    private var persists: Bool { options.specPath == nil && options.snapshotDirectory == nil }

    /// Le dossier des fiches de session de l'app Claude, ou celui de `-sessionsDir`.
    var sessionsDirectory: URL { sessions.directory }

    /// Le dossier des transcriptions où se lit le brief des sessions ; nil : aucun brief n'est lu.
    var transcriptsDirectory: URL? { sessions.transcripts }

    nonisolated static var defaultSessionsDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Claude/claude-code-sessions", isDirectory: true)
    }

    /// La feuille de route de l'icône de la barre des menus.
    var primary: RoadmapTracker? { trackers.first { $0.path == followed.primary } ?? trackers.first }

    var primaryState: RoadmapState { primary?.state ?? .failed(.noSpecChosen) }

    var anyPanelVisible: Bool { trackers.contains(where: \.isPanelVisible) }

    func start() {
        sessions.start()
        followed = loadFollowed()
        // Reprise des anciens réglages, une seule fois : la place d'avant (`JalonsFrise`) l'emporte sur une place
        // laissée sous le nom propre à la spec par une mise au point, et la liste est aussitôt enregistrée.
        if persists, defaults.data(forKey: Self.followedKey) == nil,
           let legacy = defaults.string(forKey: Self.legacySpecPathKey) {
            NSWindow.removeFrame(usingName: RoadmapTracker.frameName(for: legacy))
            save()
        }
        for path in followed.paths { trackers.append(makeTracker(path)) }
        for tracker in trackers {
            tracker.start()
            if options.snapshotDirectory != nil || followed.visible.contains(tracker.path) { tracker.showPanel() }
        }
        if let directory = options.snapshotDirectory {
            Task { await DebugCapture.run(model: self, directory: directory) }
        }
    }

    /// La liste suivie : celle de `-specPath`, sinon celle enregistrée, sinon celle reprise des anciens réglages.
    private func loadFollowed() -> FollowedRoadmaps {
        if let path = options.specPath {
            return FollowedRoadmaps(legacyPath: standardized(URL(fileURLWithPath: path)), legacyVisible: true)
        }
        return Self.storedFollowed(in: defaults)
    }

    /// La liste enregistrée dans `defaults`, sinon celle reprise des anciens réglages. Partagée avec le relevé
    /// `-releveICloud`, qui la lit hors de l'acteur principal.
    nonisolated static func storedFollowed(in defaults: UserDefaults) -> FollowedRoadmaps {
        if let data = defaults.data(forKey: followedKey),
           let decoded = try? JSONDecoder().decode(FollowedRoadmaps.self, from: data) {
            return decoded
        }
        return FollowedRoadmaps(legacyPath: defaults.string(forKey: legacySpecPathKey),
                                legacyVisible: defaults.bool(forKey: legacyPanelVisibleKey))
    }

    /// Enregistre la liste suivie (sauf en mise au point, voir `persists`).
    private func save() {
        guard persists, let data = try? JSONEncoder().encode(followed) else { return }
        defaults.set(data, forKey: Self.followedKey)
    }

    /// Un suivi de plus. Sa frise, à sa première ouverture, se pose à gauche de celles déjà visibles sur son écran
    /// (voir `FloatingPanelController`).
    private func makeTracker(_ path: String, fallbackFrameNames: [String] = []) -> RoadmapTracker {
        let legacy = defaults.string(forKey: Self.legacySpecPathKey) == path ? [Self.legacyFrameName] : []
        return RoadmapTracker(path: path, model: self, options: options, fallbackFrameNames: fallbackFrameNames + legacy,
                              remembersFrame: persists)
    }

    /// Le chemin enregistré dans la liste suivie et affiché.
    private func standardized(_ url: URL) -> String { url.standardizedFileURL.path }

    /// Le suivi de cette spec, même atteinte par un autre chemin (lien symbolique, casse) : comparé sur le chemin réel.
    private func tracker(following url: URL) -> RoadmapTracker? {
        let real = canonicalPath(url)
        return trackers.first { canonicalPath($0.specURL) == real }
    }

    /// Suit une spec de plus et affiche sa frise ; une spec déjà suivie montre simplement la sienne.
    func add(_ url: URL) {
        if let existing = tracker(following: url) {
            existing.revealPanel()
            return
        }
        let path = standardized(url)
        followed.add(path)
        save()
        let tracker = makeTracker(path)
        trackers.append(tracker)
        tracker.start()
        tracker.revealPanel()
    }

    /// Le son d'alerte du système ; remplacé dans les tests.
    @ObservationIgnored var alert: () -> Void = { NSSound.beep() }

    /// Les fichiers que le système ouvre dans Jalons (`open -a Jalons`, « Ouvrir avec ») : chacun suit le chemin du
    /// menu. Un fichier refusé (ni Markdown ni texte) n'est pas suivi, et l'alerte sonne une fois, pour qu'un clic sans
    /// effet ne passe pas pour un oubli. Une mise au point (`-specPath`, capture) suit sa seule spec : elle refuse tout.
    func receive(_ urls: [URL]) {
        guard persists else {
            if !urls.isEmpty { alert() }
            return
        }
        let accepted = urls.filter(SpecIntake.accepts)
        for url in accepted { add(url) }
        if accepted.count < urls.count { alert() }
    }

    func addInteractively() {
        for url in pickSpecs(title: "Ajouter des feuilles de route", prompt: "Suivre", multiple: true) { add(url) }
    }

    /// Une spec illisible ou sans phase : en suivre une autre à sa place, avec la même frise.
    func replaceInteractively(_ tracker: RoadmapTracker) {
        guard let url = pickSpecs(title: "Remplacer la feuille de route", prompt: "Suivre", multiple: false).first else {
            return
        }
        replace(tracker, with: url)
    }

    /// Suit `url` à la place de `tracker`, au même rang et à la même place. Si `url` est déjà suivie, l'ancienne est
    /// simplement retirée, et la frise de l'autre montrée seulement si celle de l'ancienne l'était.
    func replace(_ tracker: RoadmapTracker, with url: URL) {
        guard let index = trackers.firstIndex(where: { $0 === tracker }) else { return }
        let existing = self.tracker(following: url)
        guard existing !== tracker else { return }
        let path = existing?.path ?? standardized(url)
        let wasVisible = tracker.isPanelVisible
        followed.replace(tracker.path, with: path)
        save()
        tracker.stop()
        trackers.remove(at: index)
        if let existing {
            if wasVisible { existing.showPanel() }
            return
        }
        let replacement = makeTracker(path, fallbackFrameNames: [tracker.frameName])
        trackers.insert(replacement, at: index)
        replacement.start()
        if wasVisible { replacement.showPanel() }
    }

    /// Ne suit plus cette feuille de route : sa surveillance s'arrête et sa frise se ferme.
    func remove(_ tracker: RoadmapTracker) {
        followed.remove(tracker.path)
        save()
        if persists { NSWindow.removeFrame(usingName: tracker.frameName) }
        tracker.stop()
        trackers.removeAll { $0 === tracker }
    }

    /// Celle que l'icône de la barre des menus montre.
    func setPrimary(_ tracker: RoadmapTracker) {
        followed.setPrimary(tracker.path)
        save()
    }

    func showAllPanels() { trackers.forEach { $0.showPanel() } }

    /// « Afficher toutes les frises » : celles qui étaient masquées emmènent l'utilisateur les voir (voir `revealPanel`).
    func revealAllPanels() { trackers.forEach { $0.isPanelVisible ? $0.showPanel() : $0.revealPanel() } }

    func hideAllPanels() { trackers.forEach { $0.hidePanel() } }

    /// Appelée par une frise quand elle s'ouvre ou se ferme ; mémorisée pour la rouvrir au prochain lancement.
    func panelVisibilityChanged(_ tracker: RoadmapTracker, _ visible: Bool) {
        guard followed.paths.contains(tracker.path), followed.visible.contains(tracker.path) != visible else { return }
        followed.setVisible(tracker.path, visible)
        save()
    }

    /// Replie ou déplie les attentes en tête d'une frise ; mémorisé pour le prochain lancement.
    func setWaitsFolded(_ tracker: RoadmapTracker, _ areFolded: Bool) {
        followed.setWaitsFolded(tracker.path, areFolded)
        save()
    }

    /// Le sélecteur de fichiers, limité aux specs Markdown.
    private func pickSpecs(title: String, prompt: String, multiple: Bool) -> [URL] {
        let openPanel = NSOpenPanel()
        openPanel.title = title
        openPanel.message = "La spec dont la feuille de route liste les phases (« - [ ] Phase 1 : … »)."
        openPanel.prompt = prompt
        openPanel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText, .plainText]
        openPanel.allowsMultipleSelection = multiple
        NSApp.activate()
        return openPanel.runModal() == .OK ? openPanel.urls : []
    }

    /// Se cale sur l'état réel de l'ouverture à la connexion, qui a pu changer dans Réglages Système.
    func refreshLaunchAtLogin() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
        if launchAtLogin { launchAtLoginNote = nil }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        // L'état a pu changer dans Réglages Système depuis la dernière lecture : on se cale dessus sans rien appeler.
        if (SMAppService.mainApp.status == .enabled) == enabled {
            launchAtLogin = enabled
            launchAtLoginNote = nil
            return
        }
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            launchAtLoginNote = SMAppService.mainApp.status == .requiresApproval
                ? "À autoriser dans Réglages Système › Général › Ouverture" : nil
        } catch {
            launchAtLoginNote = "Ouverture à la connexion impossible : \(error.localizedDescription)"
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}
