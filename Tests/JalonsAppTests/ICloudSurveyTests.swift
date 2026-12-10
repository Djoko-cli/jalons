import Foundation
import JalonsCore
import JalonsSnapshot
import Testing
@testable import Jalons

// Le relevé en fonction pure : feuilles, attentes et enregistrements inventés. Aucun titre ni aucune question ne doit
// sortir dans les deux textes.

private let macOne = "mac-0000000000000001"
private let macTwo = "mac-0000000000000002"
private let titleMark = "Titre-ESSAI-7f3a"
private let questionMark = "Question-ESSAI-91c2"
private let published = Date(timeIntervalSince1970: 1_700_000_000)
private let created = Date(timeIntervalSince1970: 1_699_000_000)

private func local(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = .current
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
    return formatter.string(from: date)
}

private func wait(_ id: String) -> WaitSnapshot {
    WaitSnapshot(id: id, kind: .question, detail: questionMark, sessionTitle: titleMark,
                 since: Date(timeIntervalSince1970: 1_699_900_000))
}

private func task(_ label: String, _ steps: [StepState]) -> TaskSnapshot {
    TaskSnapshot(label: "\(label) \(titleMark)", state: .todo, count: nil, isNext: false,
                 steps: steps.map { StepSnapshot(label: "étape \(titleMark)", state: $0) })
}

private func plan(_ name: String, tasks: [TaskSnapshot], waits: [WaitSnapshot] = []) -> PlanSnapshot {
    PlanSnapshot(name: name, title: titleMark, copyName: nil, checked: 0, total: 0, deferred: 0, tasks: tasks, waits: waits)
}

private func phase(_ number: Int, plans: [PlanSnapshot]) -> PhaseSnapshot {
    PhaseSnapshot(number: number, title: titleMark, state: .current, progress: 0.5, subtitle: titleMark,
                  subtitleIsWarning: false, plans: plans, unreadablePlans: [])
}

private func snapshot(key: String, rank: Int, phases: [PhaseSnapshot], waits: [WaitSnapshot]) -> RoadmapSnapshot {
    RoadmapSnapshot(format: 1, key: key, rank: rank, title: titleMark, specName: "spec.md",
                    computedAt: Date(timeIntervalSince1970: 1_699_999_000), failure: nil, progress: 0.5,
                    summary: titleMark, headline: titleMark, phases: phases, warnings: [], sessions: .read, notices: [],
                    waits: waits, pointer: nil)
}

private let sheetA = snapshot(
    key: "~/Dev/projet-a/spec-a.md", rank: 0,
    phases: [
        phase(1, plans: [
            plan("phase-1a.md", tasks: [task("T1", [.done, .done, .todo]), task("T2", [.deferred, .next])],
                 waits: [wait("attente-session-2-tour-1")]),
            plan("phase-1b.md", tasks: [task("T3", [])]),
        ]),
        phase(2, plans: [plan("phase-2.md", tasks: [task("T4", [.done])])]),
    ],
    waits: [wait("attente-session-1-tour-1")])
private let sheetB = snapshot(key: "~/Dev/projet-b/spec-b.md", rank: 1, phases: [],
                              waits: [wait("attente-session-1-tour-1")])

private func nameOf(_ snapshot: RoadmapSnapshot) -> String {
    RecordNaming.feuille(mac: macOne, key: snapshot.key)
}

private func desiredSheet(_ snapshot: RoadmapSnapshot) throws -> DesiredRecord {
    let data = try snapshot.encoded()
    return DesiredRecord(name: nameOf(snapshot), payload: .feuille(format: 1, instantane: data, specName: "spec.md"),
                         digest: Data())
}

private func desiredWait(_ name: String, home: RoadmapSnapshot) -> DesiredRecord {
    DesiredRecord(name: name, payload: .attente(feuille: nameOf(home), titreFeuille: titleMark, question: questionMark,
                                                depuis: Date(timeIntervalSince1970: 1_699_900_000)),
                  digest: Data())
}

private func storedSheet(_ name: String, mac: String, data: Data?, format: Int? = 1) -> StoredRecord {
    StoredRecord(name: name, kind: .feuille, mac: mac, publishedAt: published, createdAt: created, format: format,
                 instantane: data)
}

@Suite struct ICloudSurveyTests {
    @Test func theSurveyCountsWithoutTitlesOrQuestions() throws {
        let dataA = try sheetA.encoded()
        let dataB = try sheetB.encoded()
        let desired = [try desiredSheet(sheetA), try desiredSheet(sheetB),
                       desiredWait("attente-session-1-tour-1", home: sheetA),
                       desiredWait("attente-session-2-tour-1", home: sheetA)]
        let stored = [
            storedSheet(nameOf(sheetA), mac: macOne, data: dataA),
            storedSheet("feuille-0000000000000099", mac: macOne, data: Data("pas du JSON".utf8)),
            storedSheet("feuille-00000000000000aa", mac: macTwo, data: dataB),
            StoredRecord(name: "attente-session-1-tour-1", kind: .attente, mac: macOne, publishedAt: nil,
                         createdAt: created, format: nil, instantane: nil),
            StoredRecord(name: "attente-autre-1", kind: .attente, mac: macTwo, publishedAt: nil, createdAt: created,
                         format: nil, instantane: nil),
        ]
        let report = ICloudSurvey.report(snapshots: [sheetA, sheetB], desired: desired, stored: stored,
                                         missingReason: nil, mac: macOne)
        let counts = report.instantanes.split(separator: "\n").map(String.init)
        let cloud = report.icloud.split(separator: "\n").map(String.init)

        // Une ligne par feuille, une par plan, puis les totaux.
        #expect(counts.contains("feuille | rang 0 | \(nameOf(sheetA)) | \(dataA.count) octets | 2 phases | 3 plans | 4 tâches | 6 étapes | 2 attentes"))
        #expect(counts.contains("feuille | rang 1 | \(nameOf(sheetB)) | \(dataB.count) octets | 0 phases | 0 plans | 0 tâches | 0 étapes | 1 attentes"))
        let h1a = RecordNaming.stableHash("phase-1a.md")
        let h1b = RecordNaming.stableHash("phase-1b.md")
        let h2 = RecordNaming.stableHash("phase-2.md")
        #expect(counts.contains("plan | rang 0 | \(h1a) | 2 tâches | 5 étapes | 2 faites | 1 reportées"))
        #expect(counts.contains("plan | rang 0 | \(h1b) | 1 tâches | 0 étapes | 0 faites | 0 reportées"))
        #expect(counts.contains("plan | rang 0 | \(h2) | 1 tâches | 1 étapes | 1 faites | 0 reportées"))
        #expect(counts.contains("fiches des sessions | lues"))
        #expect(counts.contains("totaux | 2 feuilles | 3 plans | 4 tâches | 6 étapes | 3 attentes"))
        #expect(counts.last == "attentes distinctes | 2")

        // Une ligne par enregistrement, de ce Mac ou d'un autre.
        #expect(cloud.contains("Feuille | \(nameOf(sheetA)) | ce Mac | publié \(local(published)) | créé \(local(created)) | format 1 | \(dataA.count) octets | 2 phases | 3 plans | 4 tâches | 6 étapes | 2 attentes"))
        #expect(cloud.contains("Feuille | feuille-0000000000000099 | ce Mac | publié \(local(published)) | créé \(local(created)) | format 1 | 11 octets | instantané illisible"))
        #expect(cloud.contains("Feuille | feuille-00000000000000aa | autre Mac | publié \(local(published)) | créé \(local(created)) | format 1 | \(dataB.count) octets | 0 phases | 0 plans | 0 tâches | 0 étapes | 1 attentes"))
        #expect(cloud.contains("Attente | attente-session-1-tour-1 | ce Mac | publié - | créé \(local(created)) | format - | octets -"))
        #expect(cloud.contains("Attente | attente-autre-1 | autre Mac | publié - | créé \(local(created)) | format - | octets -"))

        // La comparaison : ce Mac contre ce qu'il calcule ici.
        #expect(cloud.contains("comparaison feuilles | calculées 2 | dans iCloud 2 | manquantes 1 | en trop 1"))
        #expect(cloud.contains("comparaison attentes | calculées 2 | dans iCloud 1 | manquantes 1 | en trop 0"))
        #expect(cloud.contains("manquante | \(nameOf(sheetB))"))
        #expect(cloud.contains("en trop | feuille-0000000000000099"))
        #expect(cloud.contains("manquante | attente-session-2-tour-1"))

        for text in [report.instantanes, report.icloud] {
            #expect(!text.contains(titleMark))
            #expect(!text.contains(questionMark))
            #expect(!text.contains("pas du JSON"))
            #expect(!text.contains("spec-a.md"))
        }
    }

    @Test func theSurveyCountsAlerts() throws {
        let mine = AlerteVoulue(nom: "alerte-1700000000000", niveau: .actif, nombre: 2, feuille: nameOf(sheetA),
                                titreFeuille: titleMark, question: questionMark,
                                depuis: Date(timeIntervalSince1970: 1_699_900_000))
        let desired = [try desiredSheet(sheetA),
                       DesiredRecord(name: mine.nom, payload: .alerte(mine), digest: Data())]
        func stored(_ name: String, mac: String) -> StoredRecord {
            StoredRecord(name: name, kind: .alerte, mac: mac, publishedAt: nil, createdAt: created, format: nil,
                         instantane: nil)
        }
        let records = [storedSheet(nameOf(sheetA), mac: macOne, data: try sheetA.encoded()),
                       stored("alerte-1700000000000", mac: macOne), stored("alerte-1600000000000", mac: macOne),
                       stored("alerte-1500000000000", mac: macTwo)]
        let report = ICloudSurvey.report(snapshots: [sheetA], desired: desired, stored: records, missingReason: nil,
                                         mac: macOne)
        let cloud = report.icloud.split(separator: "\n").map(String.init)
        #expect(cloud.contains("Alerte | alerte-1700000000000 | ce Mac | publié - | créé \(local(created)) | format - | octets -"))
        #expect(cloud.contains("Alerte | alerte-1500000000000 | autre Mac | publié - | créé \(local(created)) | format - | octets -"))
        #expect(cloud.contains("comparaison alertes | calculées 1 | dans iCloud 2 | manquantes 0 | en trop 1"))
        #expect(cloud.contains("en trop | alerte-1600000000000"))
        #expect(!cloud.contains { $0.hasPrefix("Autre | alerte-") })
        // Le témoin : l'alerte voulue absente de la zone se dit manquante.
        let lacking = ICloudSurvey.report(snapshots: [sheetA], desired: desired, stored: [records[0]], missingReason: nil,
                                          mac: macOne)
        #expect(lacking.icloud.split(separator: "\n").contains("manquante | alerte-1700000000000"))
        #expect(lacking.icloud.contains("comparaison alertes | calculées 1 | dans iCloud 0 | manquantes 1 | en trop 0"))
        for text in [report.instantanes, report.icloud, lacking.icloud] {
            #expect(!text.contains(titleMark))
            #expect(!text.contains(questionMark))
        }
    }

    @Test func theSurveyWithoutEntitlementsSaysSoAndNothingElse() throws {
        let report = ICloudSurvey.report(snapshots: [sheetA, sheetB], desired: [try desiredSheet(sheetA)], stored: nil,
                                         missingReason: "app construite sans profil", mac: macOne)
        #expect(report.icloud == "droits iCloud absents : app construite sans profil\n")
        #expect(report.instantanes.split(separator: "\n").contains { $0.hasPrefix("feuille | rang 0 | ") })
        for text in [report.instantanes, report.icloud] {
            #expect(!text.contains(titleMark))
            #expect(!text.contains(questionMark))
        }
    }
}
