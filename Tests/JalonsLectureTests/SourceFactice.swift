import Foundation
@testable import JalonsLecture

/// Une source qui joue une suite de pages et d'erreurs, compte ses appels et ses appels en vol, et peut retenir
/// chaque appel derrière une porte que le test ouvre. Aucune attente en temps réel : tout passe par la porte et
/// par `attendreAppels`, qui se réveille exactement quand le nombre d'appels est atteint.
actor SourceFactice: SourceZone {
    enum Reponse: Sendable {
        case page(PageZone)
        case erreur(ErreurLecture)
    }

    private var reponses: [Reponse]
    private let reponseAbonnement: Result<String, ErreurLecture>
    private var reponsesZone: [Result<String, ErreurLecture>]
    private var reponsesAbonnerAlertes: [Result<String, ErreurLecture>]
    private var reponsesDesabonnerAlertes: [Result<String, ErreurLecture>]
    private var porteFermee: Bool
    private var retenus: [CheckedContinuation<Void, Never>] = []
    private var guetteurs: [UUID: (Int, CheckedContinuation<Void, Never>)] = [:]

    private(set) var appels = 0
    private(set) var termines = 0
    private(set) var enVol = 0
    private(set) var maxEnVol = 0
    private(set) var depuisRecus: [Data?] = []
    private(set) var abonnements = 0
    private(set) var abonnementsAlertes = 0
    private(set) var desabonnementsAlertes = 0
    /// L'ordre des appels d'abonnement : `zone`, `+` (attentes enregistrées), `-` (attentes retirées).
    private(set) var appelsAbonnement: [String] = []
    /// Les retraits de l'ancien abonnement `jalons-attentes` (hors de `appelsAbonnement`).
    private(set) var retraitsHeritage = 0
    private var reponsesHeritage: [Result<String, ErreurLecture>]

    init(_ reponses: [Reponse], porteFermee: Bool = false,
         abonnement: Result<String, ErreurLecture> = .success("abonnement=ok"),
         abonnementsZone: [Result<String, ErreurLecture>] = [],
         abonnerAlertes: [Result<String, ErreurLecture>] = [],
         desabonnerAlertes: [Result<String, ErreurLecture>] = [],
         heritage: [Result<String, ErreurLecture>] = []) {
        self.reponsesHeritage = heritage
        self.reponses = reponses
        self.reponsesZone = abonnementsZone
        self.reponsesAbonnerAlertes = abonnerAlertes
        self.reponsesDesabonnerAlertes = desabonnerAlertes
        self.porteFermee = porteFermee
        self.reponseAbonnement = abonnement
    }

    func ouvrirPorte() {
        porteFermee = false
        let enAttente = retenus
        retenus = []
        for c in enAttente { c.resume() }
    }

    /// Rend la main dès que le nombre d'appels reçus atteint `n` (appels retenus par la porte compris).
    func attendreAppels(_ n: Int) async {
        if appels >= n || Task.isCancelled { return }
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
                guetteurs[id] = (n, c)
            }
        } onCancel: {
            Task { await self.abandonner(id) }
        }
    }

    private func abandonner(_ id: UUID) {
        guetteurs.removeValue(forKey: id)?.1.resume()
    }

    func changements(depuis jeton: Data?) async throws -> PageZone {
        appels += 1
        enVol += 1
        maxEnVol = max(maxEnVol, enVol)
        depuisRecus.append(jeton)
        let prets = guetteurs.filter { appels >= $0.value.0 }
        for (id, guetteur) in prets {
            guetteurs.removeValue(forKey: id)
            guetteur.1.resume()
        }
        defer {
            enVol -= 1
            termines += 1
        }
        if porteFermee {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in retenus.append(c) }
        }
        guard !reponses.isEmpty else { throw ErreurLecture.definitive("script-epuise") }
        switch reponses.removeFirst() {
        case .page(let page): return page
        case .erreur(let erreur): throw erreur
        }
    }

    func abonner() async throws -> String {
        abonnements += 1
        appelsAbonnement.append("zone")
        if !reponsesZone.isEmpty { return try reponsesZone.removeFirst().get() }
        return try reponseAbonnement.get()
    }

    func abonnerAlertes() async throws -> String {
        abonnementsAlertes += 1
        appelsAbonnement.append("+")
        if !reponsesAbonnerAlertes.isEmpty { return try reponsesAbonnerAlertes.removeFirst().get() }
        return "abonnement=jalons-alertes etat=enregistre"
    }

    func desabonnerAlertes() async throws -> String {
        desabonnementsAlertes += 1
        appelsAbonnement.append("-")
        if !reponsesDesabonnerAlertes.isEmpty { return try reponsesDesabonnerAlertes.removeFirst().get() }
        return "abonnement=jalons-alertes etat=retire"
    }

    func desabonnerAttentes() async throws -> String {
        retraitsHeritage += 1
        if !reponsesHeritage.isEmpty { return try reponsesHeritage.removeFirst().get() }
        return "abonnement=jalons-attentes etat=retire"
    }
}
