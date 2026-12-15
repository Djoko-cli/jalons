import Foundation
import Testing
@testable import JalonsSnapshot

private let t0 = Date(timeIntervalSince1970: 1_700_000_000)  // 2023-11-14T22:13:20Z
private let t1 = Date(timeIntervalSince1970: 1_700_000_100)  // 2023-11-14T22:15:00Z

private let waitQuestion = WaitSnapshot(id: "attente-s1-t1", kind: .question, detail: "Choisir A ou B",
                                        sessionTitle: "Session 1", since: t1)
private let waitReview = WaitSnapshot(id: "attente-s2-t3", kind: .review, detail: "À relire",
                                      sessionTitle: "Session 2", since: t1)

/// Le témoin : chaque champ, chaque optionnel et chaque cas d'énumération sauf `read` et `pointer.kind == .review`
/// (couverts par `minimalSample`).
private let fullSample = RoadmapSnapshot(
    format: 1, key: "~/Dev/demo/spec.md", rank: 0, title: "Feuille démo", specName: "spec.md",
    computedAt: t0, failure: "Lecture partielle", progress: 0.5, summary: "Phase 2 · 50 %",
    headline: "1 phase terminée sur 3",
    phases: [
        PhaseSnapshot(number: 1, title: "Socle", state: .done, progress: 1, subtitle: "terminée",
                      subtitleIsWarning: false, plans: [], unreadablePlans: []),
        PhaseSnapshot(
            number: 2, title: "Corps", state: .current, progress: 0.5, subtitle: "plan illisible",
            subtitleIsWarning: true,
            plans: [PlanSnapshot(
                name: "phase-2a.md", title: "Plan 2a", copyName: "wt-demo", checked: 3, total: 6, deferred: 1,
                tasks: [
                    TaskSnapshot(label: "Tâche 1", state: .done, count: "2 sur 2", isNext: false, steps: [
                        StepSnapshot(label: "Étape 1", state: .done),
                        StepSnapshot(label: "Étape 2", state: .deferred),
                    ]),
                    TaskSnapshot(label: "Tâche 2", state: .inProgress, count: "1 sur 2", isNext: true, steps: [
                        StepSnapshot(label: "Étape 3", state: .next),
                        StepSnapshot(label: "Étape 4", state: .todo),
                    ]),
                    TaskSnapshot(label: "Tâche 3", state: .todo, count: nil, isNext: false, steps: []),
                    TaskSnapshot(label: "Tâche 4", state: .deferred, count: "0 sur 1", isNext: false, steps: []),
                ],
                waits: [waitQuestion])],
            unreadablePlans: ["phase-2b.md"]),
        PhaseSnapshot(number: 3, title: "Phase 3", state: .upcoming, progress: 0, subtitle: "à venir",
                      subtitleIsWarning: false, plans: [], unreadablePlans: []),
    ],
    warnings: ["Avertissement 1"], sessions: .incomplete, notices: ["Avis 1"],
    waits: [waitQuestion, waitReview],
    pointer: WaitPointerSnapshot(homeKey: "~/Dev/demo-home/spec.md", text: "2 attentes dans une autre feuille",
                                 kind: .question, count: 2))

/// Tous les optionnels absents, `sessions` = `read`, renvoi de type « à relire ».
private let minimalSample = RoadmapSnapshot(
    format: 1, key: "/opt/demo/spec.md", rank: 3, title: "spec.md", specName: "spec.md", computedAt: t0,
    failure: nil, progress: 0, summary: "aucune phase", headline: nil, phases: [], warnings: [],
    sessions: .read, notices: [], waits: [], pointer: nil)

private let minimalWithPointer: RoadmapSnapshot = {
    var s = minimalSample
    s.pointer = WaitPointerSnapshot(homeKey: "~/Dev/demo-home/spec.md", text: "1 relecture", kind: .review, count: 1)
    return s
}()

/// Écrite à la main, une fois, relue clé par clé contre le tableau de la fiche, puis figée. Clés triées.
private let referenceJSON = [
    #"{"computedAt":"2023-11-14T22:13:20Z","failure":"Lecture partielle","format":1,"#,
    #""headline":"1 phase terminée sur 3","key":"~/Dev/demo/spec.md","notices":["Avis 1"],"phases":["#,
    #"{"number":1,"plans":[],"progress":1,"state":"done","subtitle":"terminée","subtitleIsWarning":false,"#,
    #""title":"Socle","unreadablePlans":[]},"#,
    #"{"number":2,"plans":[{"checked":3,"copyName":"wt-demo","deferred":1,"name":"phase-2a.md","tasks":["#,
    #"{"count":"2 sur 2","isNext":false,"label":"Tâche 1","state":"done","steps":["#,
    #"{"label":"Étape 1","state":"done"},{"label":"Étape 2","state":"deferred"}]},"#,
    #"{"count":"1 sur 2","isNext":true,"label":"Tâche 2","state":"inProgress","steps":["#,
    #"{"label":"Étape 3","state":"next"},{"label":"Étape 4","state":"todo"}]},"#,
    #"{"isNext":false,"label":"Tâche 3","state":"todo","steps":[]},"#,
    #"{"count":"0 sur 1","isNext":false,"label":"Tâche 4","state":"deferred","steps":[]}],"#,
    #""title":"Plan 2a","total":6,"waits":["#,
    #"{"detail":"Choisir A ou B","id":"attente-s1-t1","kind":"question","sessionTitle":"Session 1","#,
    #""since":"2023-11-14T22:15:00Z"}]}],"progress":0.5,"state":"current","subtitle":"plan illisible","#,
    #""subtitleIsWarning":true,"title":"Corps","unreadablePlans":["phase-2b.md"]},"#,
    #"{"number":3,"plans":[],"progress":0,"state":"upcoming","subtitle":"à venir","subtitleIsWarning":false,"#,
    #""title":"Phase 3","unreadablePlans":[]}],"#,
    #""pointer":{"count":2,"homeKey":"~/Dev/demo-home/spec.md","kind":"question","#,
    #""text":"2 attentes dans une autre feuille"},"progress":0.5,"rank":0,"sessions":"incomplete","#,
    #""specName":"spec.md","summary":"Phase 2 · 50 %","title":"Feuille démo","waits":["#,
    #"{"detail":"Choisir A ou B","id":"attente-s1-t1","kind":"question","sessionTitle":"Session 1","#,
    #""since":"2023-11-14T22:15:00Z"},"#,
    #"{"detail":"À relire","id":"attente-s2-t3","kind":"review","sessionTitle":"Session 2","#,
    #""since":"2023-11-14T22:15:00Z"}],"warnings":["Avertissement 1"]}"#,
].joined()

@Suite("JalonsSnapshot")
struct JalonsSnapshotTests {
    @Test func roundTripKeepsEverything() throws {
        for sample in [fullSample, minimalSample, minimalWithPointer] {
            let data = try sample.encoded()
            #expect(try RoadmapSnapshot.decode(data, recordFormat: 1).get() == sample)
        }
    }

    @Test func encodingIsTheReferenceJSON() throws {
        let text = String(decoding: try fullSample.encoded(), as: UTF8.self)
        #expect(text == referenceJSON)
    }

    @Test func currentFormatIsOne() {
        #expect(RoadmapSnapshot.currentFormat == 1)
    }

    @Test func aNewerFormatSaysUpdateTheApp() throws {
        let data = try fullSample.encoded()
        #expect(RoadmapSnapshot.decode(data, recordFormat: 2) == .failure(.newerFormat(2)))

        let future = Data(#"{"format":2,"champInconnu":{"x":1}}"#.utf8)
        #expect(RoadmapSnapshot.decode(future, recordFormat: 1) == .failure(.newerFormat(2)))
        #expect(RoadmapSnapshot.decode(future, recordFormat: 2) == .failure(.newerFormat(2)))
    }

    @Test func anUnknownStateIsUnreadableNotDefaulted() {
        let bad = referenceJSON.replacingOccurrences(of: #""label":"Tâche 4","state":"deferred""#,
                                                     with: #""label":"Tâche 4","state":"blocked""#)
        #expect(bad != referenceJSON)
        let result = RoadmapSnapshot.decode(Data(bad.utf8), recordFormat: 1)
        guard case .failure(.unreadable) = result else {
            Issue.record("attendu .unreadable, obtenu \(result)")
            return
        }
    }

    @Test func aMissingFieldIsUnreadable() throws {
        var object = try #require(JSONSerialization.jsonObject(with: Data(referenceJSON.utf8)) as? [String: Any])
        #expect(object.removeValue(forKey: "phases") != nil)
        let data = try JSONSerialization.data(withJSONObject: object)
        let result = RoadmapSnapshot.decode(data, recordFormat: 1)
        guard case .failure(.unreadable) = result else {
            Issue.record("attendu .unreadable, obtenu \(result)")
            return
        }
    }

    @Test func schemaNamesMatchTheDeployedSchema() {
        #expect(CloudSchema.container == "iCloud.io.github.djoko-cli.jalons")
        #expect(CloudSchema.zone == "Jalons")
        #expect(CloudSchema.Feuille.type == "Feuille")
        #expect(CloudSchema.Feuille.format == "format")
        #expect(CloudSchema.Feuille.instantane == "instantane")
        #expect(CloudSchema.Feuille.mac == "mac")
        #expect(CloudSchema.Feuille.publieLe == "publieLe")
        #expect(CloudSchema.Attente.type == "Attente")
        #expect(CloudSchema.Attente.feuille == "feuille")
        #expect(CloudSchema.Attente.titreFeuille == "titreFeuille")
        #expect(CloudSchema.Attente.question == "question")
        #expect(CloudSchema.Attente.depuis == "depuis")
        #expect(CloudSchema.Attente.mac == "mac")
    }

    // MARK: - Étapes avec vous et passages (phase 2 des bancs) : des champs facultatifs, absents quand ils sont vides

    /// Garde verte dès le départ, prouvée par la mutation M1 : une étape sans marque s'écrit comme avant, et un plan
    /// sans compte hors tâche n'a pas la clé.
    @Test func aStepWithoutMarkEncodesAsBefore() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let step = String(decoding: try encoder.encode(StepSnapshot(label: "a", state: .todo)), as: UTF8.self)
        #expect(step == #"{"label":"a","state":"todo"}"#)
        let plan = PlanSnapshot(name: "phase-2a.md", title: "Plan 2a", copyName: nil, checked: 0, total: 1,
                                deferred: 0, tasks: [], waits: [])
        let text = String(decoding: try encoder.encode(plan), as: UTF8.self)
        #expect(!text.contains("looseWithYou"), "\(text)")
    }

    /// Garde : l'instantané d'un Mac qui précède les champs se lit, champs nuls.
    @Test func anOldJsonReadsWithoutMarks() throws {
        let step = try JSONDecoder().decode(StepSnapshot.self, from: Data(#"{"label":"a","state":"todo"}"#.utf8))
        #expect(step.withYou == nil)
        #expect(step.passageOf == nil)
    }

    /// Garde : une app qui précède les champs (son type n'a que `label` et `state`, comme la 0.8.0) lit une étape qui
    /// les porte.
    @Test func theNewKeysDoNotStopAnOldReader() throws {
        struct EtapeDe080: Decodable { let label: String; let state: StepState }
        let data = try JSONEncoder().encode(StepSnapshot(label: "b", state: .todo, withYou: true, passageOf: 0))
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains(#""withYou":true"#) && text.contains(#""passageOf":0"#), "\(text)")
        let old = try JSONDecoder().decode(EtapeDe080.self, from: data)
        #expect(old.label == "b")
        #expect(old.state == .todo)
    }
}
