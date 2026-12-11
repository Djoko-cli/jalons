import Foundation
import Testing
@testable import JalonsCore

/// La règle des alertes de l'iPhone : présence, attentes dues, alerte voulue, mémoire. Valeurs inventées, dates fixes.
/// Les temps des tests sont des secondes après `zero` ; le fuseau des dates affichées serait `Asia/Tokyo`.
@Suite struct AlertesTests {
    private let zero = Date(timeIntervalSince1970: 1_796_750_000)

    private func at(_ secondes: TimeInterval) -> Date { zero.addingTimeInterval(secondes) }

    private func attente(_ nom: String, depuis: TimeInterval, feuille: String = "feuille-a") -> AttenteVue {
        AttenteVue(nom: nom, feuille: feuille, titreFeuille: "Titre \(feuille)", question: "Question \(nom)",
                   depuis: at(depuis))
    }

    private func decide(_ attentes: [AttenteVue], _ memoire: MemoireAlertes = MemoireAlertes(), a t: TimeInterval,
                        presence: Presence = .absent, complete: Bool = true) -> MemoireAlertes {
        DecideurAlertes.decider(attentes: attentes, presence: presence, lectureComplete: complete, memoire: memoire,
                                maintenant: at(t))
    }

    /// Vrai quand `m` porte une alerte neuve créée à l'instant `t`, du niveau, du compte et de l'attente dits.
    private func neuve(_ m: MemoireAlertes, a t: TimeInterval, _ niveau: NiveauAlerte, compte: Int,
                       de w: AttenteVue) -> Bool {
        guard let alerte = m.courante else { return false }
        return alerte.nom == RecordNaming.alerte(creeeLe: at(t)) && alerte.niveau == niveau && alerte.nombre == compte
            && alerte.question == w.question && alerte.feuille == w.feuille && alerte.titreFeuille == w.titreFeuille
            && alerte.depuis == w.depuis
    }

    /// La mémoire écrite à la main d'une alerte sonore de W1 à 120 s : les tests de « rien ne change » ne dépendent pas
    /// de ce que `decider` produit.
    private func memoireSonore() -> MemoireAlertes {
        let w1 = attente("W1", depuis: 0)
        return MemoireAlertes(annoncees: ["W1"], derniereSonore: at(120), courante: alerte(w1, .actif, 1, a: 120))
    }

    private func alerte(_ w: AttenteVue, _ niveau: NiveauAlerte, _ nombre: Int, a t: TimeInterval) -> AlerteVoulue {
        AlerteVoulue(nom: RecordNaming.alerte(creeeLe: at(t)), niveau: niveau, nombre: nombre, feuille: w.feuille,
                     titreFeuille: w.titreFeuille, question: w.question, depuis: w.depuis)
    }

    // MARK: - la présence

    @Test func absenceStartsAtFiveMinutesOfInactivity() {
        #expect(Presence.evaluer(inactivite: 0, verrouillee: false) == .devant)
        #expect(Presence.evaluer(inactivite: 299, verrouillee: false) == .devant)
        #expect(Presence.evaluer(inactivite: 300, verrouillee: false) == .absent)
        #expect(Presence.evaluer(inactivite: 3_000, verrouillee: false) == .absent)
        #expect(Presence.evaluer(inactivite: 0, verrouillee: true) == .absent)
        #expect(Presence.evaluer(inactivite: 299, verrouillee: true) == .absent)
    }

    // MARK: - la définition d'une attente due

    @Test func anAttenteIsDueAtTwoMinutes() {
        let w1 = attente("W1", depuis: 0)
        #expect(decide([w1], a: 119).courante == nil)
        #expect(decide([w1], a: 119).annoncees.isEmpty)
        let m = decide([w1], a: 120)
        #expect(neuve(m, a: 120, .actif, compte: 1, de: w1))
        #expect(m.annoncees == ["W1"])
    }

    @Test func aYoungAttenteIsNeitherCountedNorNamed() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 100)
        let m = decide([w1, w2], a: 150)
        #expect(neuve(m, a: 150, .actif, compte: 1, de: w1))
        #expect(m.annoncees == ["W1"])
    }

    // MARK: - la première alerte et le quart d'heure

    @Test func theFirstAlertSounds() {
        let w1 = attente("W1", depuis: 0)
        let m = decide([w1], a: 500)
        #expect(m.courante?.niveau == .actif)
        #expect(m.derniereSonore == at(500))
        #expect(m.annoncees == ["W1"])
    }

    @Test func theNextSoundWaitsFifteenMinutes() {
        let w2 = attente("W2", depuis: -500)
        let avant = MemoireAlertes(annoncees: [], derniereSonore: at(0), courante: nil)
        let juste = decide([w2], avant, a: 899)
        #expect(juste.courante?.niveau == .passif)
        #expect(juste.derniereSonore == at(0))
        let ensuite = decide([w2], avant, a: 900)
        #expect(ensuite.courante?.niveau == .actif)
        #expect(ensuite.derniereSonore == at(900))
    }

    @Test func anAnnouncedAttenteNeverSoundsAgain() {
        let w1 = attente("W1", depuis: 0)
        let apres = memoireSonore()
        for t in [121.0, 1_000, 5_000, 100_000] {
            #expect(decide([w1], apres, a: t) == apres)
        }
    }

    @Test func nothingRingsWithoutANewAttente() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 60)
        let m180 = decide([w1, w2], decide([w1, w2], a: 120), a: 180)
        #expect(m180.courante?.niveau == .passif)
        for t in [181.0, 2_000, 10_000] {
            #expect(decide([w1, w2], m180, a: t) == m180)
        }
    }

    // MARK: - le compte qui baisse

    @Test func aResolvedAttenteLowersTheCountSilently() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 60)
        let m180 = decide([w1, w2], decide([w1, w2], a: 120), a: 180)
        let m = decide([w2], m180, a: 400)
        #expect(neuve(m, a: 400, .passif, compte: 1, de: w2))
        #expect(m.derniereSonore == m180.derniereSonore)
        #expect(m.annoncees == ["W2"])
    }

    /// Même compte, autre attente : inatteignable par la seule règle, mais possible avec une mémoire relue qui n'a pas
    /// suivi (écriture perdue). L'alerte se met à jour en silence sur l'attente qui reste.
    @Test func aCurrentAlertAboutAnotherAttenteIsRenamedSilently() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 60)
        let memoire = MemoireAlertes(annoncees: ["W1", "W2"], derniereSonore: at(120),
                                     courante: alerte(w1, .actif, 1, a: 120))
        let m = decide([w2], memoire, a: 400)
        #expect(neuve(m, a: 400, .passif, compte: 1, de: w2))
        #expect(m.derniereSonore == at(120))
    }

    /// Une attente est « la même » que celle de l'alerte quand le moment, la feuille, son titre et la question sont
    /// les mêmes : un seul champ qui change suffit à mettre l'alerte à jour (règle 6), en silence.
    @Test(arguments: ["depuis", "feuille", "titreFeuille", "question"])
    func aCurrentAlertIsRenamedWhenOneFieldOfTheAttenteDiffers(champ: String) {
        let w1 = attente("W1", depuis: 0)
        let autre = AttenteVue(nom: "W1", feuille: champ == "feuille" ? "feuille-b" : w1.feuille,
                               titreFeuille: champ == "titreFeuille" ? "Autre titre" : w1.titreFeuille,
                               question: champ == "question" ? "Autre question" : w1.question,
                               depuis: champ == "depuis" ? at(30) : w1.depuis)
        let memoire = MemoireAlertes(annoncees: ["W1"], derniereSonore: at(120), courante: alerte(w1, .actif, 1, a: 120))
        let m = decide([autre], memoire, a: 400)
        #expect(neuve(m, a: 400, .passif, compte: 1, de: autre))
        #expect(m.derniereSonore == at(120))
        #expect(m.annoncees == ["W1"])
        // la même attente, inchangée : rien ne change
        #expect(decide([w1], memoire, a: 400) == memoire)
    }

    /// Absent, toutes les attentes dues déjà annoncées, mais aucune alerte en cours (retour devant le Mac, ou écriture
    /// perdue) : elles se réannoncent en silence, une seule fois (règle 6 bis, Tâche 10, étapes 12 et 13).
    @Test func withoutACurrentAlertAnnouncedAttentesAreReannouncedSilently() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 60)
        let un = MemoireAlertes(annoncees: ["W1"], derniereSonore: at(120), courante: nil)
        let deux = MemoireAlertes(annoncees: ["W1", "W2"], derniereSonore: at(120), courante: nil)
        for t in [121.0, 500, 100_000] {
            let a = decide([w1], un, a: t)
            #expect(neuve(a, a: t, .passif, compte: 1, de: w1))
            #expect(a.derniereSonore == at(120) && a.annoncees == ["W1"])
            let b = decide([w1, w2], deux, a: t + 100)
            #expect(neuve(b, a: t + 100, .passif, compte: 2, de: w2))
            #expect(b.derniereSonore == at(120) && b.annoncees == ["W1", "W2"])
        }
    }

    // MARK: - deux attentes du même moment

    /// À `depuis` égal, la plus récente est celle de plus grand nom, quel que soit l'ordre de la liste (règle de
    /// départage) : le résultat ne dépend pas de l'ordre de lecture des fiches.
    @Test func twoAttentesOfTheSameMomentAreTiedByName() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 0)
        // W2 est lue la première, mais W1 est la première dans l'ordre des noms
        for liste in [[w2, w1], [w1, w2]] {
            let m = decide(liste, a: 120)
            #expect(neuve(m, a: 120, .actif, compte: 2, de: w2))
        }
        // règle 6 : l'alerte parlait de W1, le compte est le même, la plus récente est W2 : elle se met à jour
        let memoire = MemoireAlertes(annoncees: ["W1", "W2"], derniereSonore: at(120),
                                     courante: alerte(w1, .actif, 2, a: 120))
        for liste in [[w2, w1], [w1, w2]] {
            let m = decide(liste, memoire, a: 400)
            #expect(neuve(m, a: 400, .passif, compte: 2, de: w2))
        }
        // l'alerte parlait déjà de W2 : rien ne change, quel que soit l'ordre
        let deja = MemoireAlertes(annoncees: ["W1", "W2"], derniereSonore: at(120),
                                  courante: alerte(w2, .actif, 2, a: 120))
        for liste in [[w2, w1], [w1, w2]] {
            #expect(decide(liste, deja, a: 400) == deja)
        }
    }

    // MARK: - devant le Mac

    @Test func presentNothingIsAnnounced() {
        let w1 = attente("W1", depuis: 0)
        for t in [120.0, 500, 5_000] {
            #expect(decide([w1], a: t, presence: .devant) == MemoireAlertes())
        }
    }

    @Test func anAttenteSeenWhilePresentIsAnnouncedWhenLeaving() {
        let w1 = attente("W1", depuis: 0)
        #expect(decide([w1], a: 130, presence: .devant).courante == nil)
        // il repart dix secondes après l'échéance : l'alerte part aussitôt
        let m = decide([w1], a: 130, presence: .absent)
        #expect(neuve(m, a: 130, .actif, compte: 1, de: w1))
    }

    @Test func whilePresentTheCurrentAlertIsRetractedAndTheCountWaitsForTheDeparture() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 60)
        let m180 = decide([w1, w2], decide([w1, w2], a: 120), a: 180)
        // W1 se règle pendant que Djoko est devant : l'alerte se retire, la réannonce attend son départ
        let devant = decide([w2], m180, a: 400, presence: .devant)
        #expect(devant.courante == nil)
        #expect(devant.annoncees == ["W2"])
        let parti = decide([w2], devant, a: 450)
        #expect(neuve(parti, a: 450, .passif, compte: 1, de: w2))
    }

    // MARK: - le retour devant le Mac (Tâche 10, étapes 12 et 13)

    /// Devant le Mac, l'alerte en place se retire ; la mémoire garde le dernier son et les attentes annoncées.
    @Test func comingBackRetractsTheCurrentAlertAndKeepsTheMemoryOfTheSound() {
        let w1 = attente("W1", depuis: 0)
        let m = decide([w1], memoireSonore(), a: 400, presence: .devant)
        #expect(m.courante == nil)
        #expect(m.annoncees == ["W1"])
        #expect(m.derniereSonore == at(120))
    }

    /// Au départ suivant, ce qui attend encore et a déjà été annoncé se réannonce en silence, même le quart d'heure
    /// passé (D10 : une attente annoncée ne sonne plus), sous un nom neuf et au compte des attentes dues.
    @Test func leavingAgainReannouncesTheAnnouncedAttentesSilently() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 60)
        let devant = decide([w1, w2], decide([w1, w2], decide([w1, w2], a: 120), a: 180), a: 400, presence: .devant)
        #expect(devant.courante == nil)
        for t in [401.0, 5_000, 100_000] {
            let m = decide([w1, w2], devant, a: t)
            #expect(neuve(m, a: t, .passif, compte: 2, de: w2))
            #expect(m.derniereSonore == devant.derniereSonore)
            #expect(m.annoncees == ["W1", "W2"])
        }
    }

    /// La réannonce est unique : une fois en place, plus rien ne change tant que rien ne change.
    @Test func aReannouncedAlertIsStable() {
        let w1 = attente("W1", depuis: 0)
        let devant = decide([w1], memoireSonore(), a: 400, presence: .devant)
        let reannoncee = decide([w1], devant, a: 5_000)
        #expect(reannoncee.courante != nil)
        for t in [5_001.0, 9_000, 100_000] {
            #expect(decide([w1], reannoncee, a: t) == reannoncee)
        }
    }

    /// Une attente neuve, le quart d'heure passé, sonne au départ comme avant, devant ou non entre-temps.
    @Test func aNewAttentePastFifteenMinutesStillSoundsOnLeaving() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 1_000)
        let devant = decide([w1, w2], memoireSonore(), a: 1_200, presence: .devant)
        #expect(devant.courante == nil)
        let m = decide([w1, w2], devant, a: 1_210)
        #expect(neuve(m, a: 1_210, .actif, compte: 2, de: w2))
        #expect(m.derniereSonore == at(1_210))
    }

    // MARK: - plus rien

    @Test func noAttenteClearsTheAlert() {
        let m = memoireSonore()
        #expect(m.courante != nil)
        let vide = decide([], m, a: 400)
        #expect(vide.courante == nil)
        #expect(vide.annoncees.isEmpty)
        #expect(vide.derniereSonore == m.derniereSonore)
        // devant aussi, et une attente encore jeune ne garde rien
        #expect(decide([], m, a: 400, presence: .devant).courante == nil)
        #expect(decide([attente("W9", depuis: 390)], m, a: 400).courante == nil)
    }

    @Test func anIncompleteReadingKeepsTheAlertAndAnnouncesNothing() {
        let w1 = attente("W1", depuis: 0)
        let m = memoireSonore()
        #expect(decide([], m, a: 400, complete: false) == m)
        #expect(decide([w1], m, a: 400, complete: false) == m)
        let w2 = attente("W2", depuis: 0)
        #expect(decide([w1, w2], m, a: 400, complete: false) == m)
        #expect(decide([w2], MemoireAlertes(), a: 400, complete: false) == MemoireAlertes())
    }

    // MARK: - la prochaine échéance

    @Test func theNextInstantIsTheNearestDueTime() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 30)
        let w3 = attente("W3", depuis: 60)
        func prochain(_ t: TimeInterval, _ presence: Presence = .absent, _ liste: [AttenteVue]? = nil) -> Date? {
            DecideurAlertes.prochainInstant(attentes: liste ?? [w3, w1, w2], presence: presence,
                                            memoire: MemoireAlertes(), maintenant: at(t))
        }
        #expect(prochain(10) == at(120))
        #expect(prochain(119) == at(120))
        #expect(prochain(120) == at(150))
        #expect(prochain(149) == at(150))
        #expect(prochain(150) == at(180))
        #expect(prochain(180) == nil)
        #expect(prochain(10, .devant) == nil)
        #expect(prochain(10, .absent, []) == nil)
    }

    // MARK: - la mémoire

    @Test func theMemoryRoundTripsThroughJSON() throws {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 60)
        let m = decide([w1, w2], decide([w1, w2], a: 120), a: 180)
        #expect(m.courante != nil && m.derniereSonore != nil && m.annoncees.count == 2)
        let data = try JSONEncoder().encode(m)
        #expect(try JSONDecoder().decode(MemoireAlertes.self, from: data) == m)
        let vide = try JSONEncoder().encode(MemoireAlertes())
        #expect(try JSONDecoder().decode(MemoireAlertes.self, from: vide) == MemoireAlertes())
        let presence = try JSONEncoder().encode(Presence.absent)
        #expect(try JSONDecoder().decode(Presence.self, from: presence) == .absent)
    }

    @Test func theAlertNameCarriesItsCreationMilliseconds() {
        #expect(RecordNaming.alerte(creeeLe: Date(timeIntervalSince1970: 1_796_750_116.789)) == "alerte-1796750116789")
        #expect(RecordNaming.alerte(creeeLe: Date(timeIntervalSince1970: 1_796_750_116)) == "alerte-1796750116000")
        #expect(RecordNaming.alerte(creeeLe: at(1)) != RecordNaming.alerte(creeeLe: at(0)))
    }

    // MARK: - la table de scénarios

    @Test func scenarioA_presentThenLeavingSoundsOnceAt200() {
        let w1 = attente("W1", depuis: 0)
        var m = decide([w1], a: 120, presence: .devant)
        m = decide([w1], m, a: 199, presence: .devant)
        #expect(m == MemoireAlertes())
        m = decide([w1], m, a: 200)
        #expect(neuve(m, a: 200, .actif, compte: 1, de: w1))
        #expect(m.annoncees == ["W1"])
    }

    @Test func scenarioB_anAttenteSettledAt90NeverAlerts() {
        let w1 = attente("W1", depuis: 0)
        var m = decide([w1], a: 60)
        m = decide([], m, a: 90)
        m = decide([], m, a: 120)
        m = decide([], m, a: 500)
        #expect(m == MemoireAlertes())
    }

    @Test func scenarioC_anIncompleteReadingDelaysTheSoundToTheNextCompleteOne() {
        let w1 = attente("W1", depuis: 0)
        var m = decide([w1], a: 100)
        #expect(m == MemoireAlertes())
        for t in [110.0, 120, 130] {
            m = decide([w1], m, a: t, complete: false)
            #expect(m == MemoireAlertes())
        }
        m = decide([w1], m, a: 140)
        #expect(neuve(m, a: 140, .actif, compte: 1, de: w1))
    }

    @Test func scenarioD_threeAttentesSoundOnceThenUpdateSilently() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 180)
        let w3 = attente("W3", depuis: 360)
        var m = decide([w1], a: 119)
        #expect(m.courante == nil)
        m = decide([w1], m, a: 120)
        #expect(neuve(m, a: 120, .actif, compte: 1, de: w1))
        m = decide([w1, w2], m, a: 299)
        #expect(neuve(m, a: 120, .actif, compte: 1, de: w1))
        m = decide([w1, w2], m, a: 300)
        #expect(neuve(m, a: 300, .passif, compte: 2, de: w2))
        m = decide([w1, w2, w3], m, a: 479)
        #expect(neuve(m, a: 300, .passif, compte: 2, de: w2))
        m = decide([w1, w2, w3], m, a: 480)
        #expect(neuve(m, a: 480, .passif, compte: 3, de: w3))
        #expect(m.derniereSonore == at(120))
        #expect(m.annoncees == ["W1", "W2", "W3"])
    }

    @Test func scenarioDPrime_twoCloseAttentesNameTheMostRecent() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 60)
        var m = decide([w1, w2], a: 120)
        #expect(neuve(m, a: 120, .actif, compte: 1, de: w1))
        m = decide([w1, w2], m, a: 180)
        #expect(neuve(m, a: 180, .passif, compte: 2, de: w2))
    }

    @Test func scenarioE_aReturnThenALaterAttenteStaysSilentUnderFifteenMinutes() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 300)
        var m = decide([w1], a: 120)
        #expect(neuve(m, a: 120, .actif, compte: 1, de: w1))
        m = decide([w1], m, a: 200, presence: .devant)
        m = decide([w1, w2], m, a: 300, presence: .devant)
        m = decide([w1, w2], m, a: 999, presence: .devant)
        #expect(m.annoncees == ["W1"])
        m = decide([w1, w2], m, a: 1_000)
        #expect(neuve(m, a: 1_000, .passif, compte: 2, de: w2))
        #expect(m.derniereSonore == at(120))
    }

    @Test func scenarioF_twoSheetsNameTheMostRecentOneAndItsSheet() {
        let w1 = attente("W1", depuis: 0, feuille: "feuille-a")
        let w2 = attente("W2", depuis: 30, feuille: "feuille-b")
        var m = decide([w1, w2], a: 120)
        #expect(neuve(m, a: 120, .actif, compte: 1, de: w1))
        m = decide([w1, w2], m, a: 150)
        #expect(neuve(m, a: 150, .passif, compte: 2, de: w2))
        #expect(m.courante?.feuille == "feuille-b")
    }

    private func apresDPrime() -> MemoireAlertes {
        let w2 = attente("W2", depuis: 60)
        return MemoireAlertes(annoncees: ["W1", "W2"], derniereSonore: at(120), courante: alerte(w2, .passif, 2, a: 180))
    }

    @Test func scenarioG_aSettledAttenteLowersTheCountAndNamesTheOther() {
        let w2 = attente("W2", depuis: 60)
        let m = decide([w2], apresDPrime(), a: 400)
        #expect(neuve(m, a: 400, .passif, compte: 1, de: w2))
    }

    @Test func scenarioH_aRestartRelearnsTheMemoryAndChangesNothing() throws {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 60)
        let avant = apresDPrime()
        let relue = try JSONDecoder().decode(MemoireAlertes.self, from: JSONEncoder().encode(avant))
        #expect(decide([w1, w2], relue, a: 500) == avant)
        // sans mémoire relue, tout se réannoncerait : c'est ce que la mémoire évite
        #expect(decide([w1, w2], a: 500) != avant)
    }

    @Test func scenarioI_bothSettledClearTheAlert() {
        let m = decide([], apresDPrime(), a: 400)
        #expect(m.courante == nil)
        #expect(m.annoncees.isEmpty)
    }

    @Test func scenarioJ_aLaterAttenteSoundsAfterFifteenMinutes() {
        let w1 = attente("W1", depuis: 0)
        let w2 = attente("W2", depuis: 1_100)
        var m = decide([w1], a: 120)
        #expect(neuve(m, a: 120, .actif, compte: 1, de: w1))
        m = decide([w1, w2], m, a: 1_219)
        #expect(neuve(m, a: 120, .actif, compte: 1, de: w1))
        m = decide([w1, w2], m, a: 1_220)
        #expect(neuve(m, a: 1_220, .actif, compte: 2, de: w2))
        #expect(m.derniereSonore == at(1_220))
    }
}
