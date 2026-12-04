import Foundation
import Testing
@testable import JalonsCore

/// Les noms des enregistrements CloudKit : stables d'un lancement à l'autre, jamais tirés du `Hasher` de Swift.
/// Les valeurs de référence viennent d'un calcul Python indépendant (registre du plan, 03/12/2026).
@Suite struct RecordNamingTests {
    @Test func stableHashMatchesTheReferenceVectors() {
        #expect(RecordNaming.stableHash("") == "cbf29ce484222325")
        #expect(RecordNaming.stableHash("a") == "af63dc4c8601ec8c")
        #expect(RecordNaming.stableHash("foobar") == "85944171f73967e8")
        #expect(RecordNaming.stableHash("jalons") == "1f5ab8918a8a0ae6")
    }

    @Test func feuilleNameDependsOnMacAndKey() {
        let key = "~/Dev/projet/docs/superpowers/specs/2026-01-01-essai-design.md"
        let name = RecordNaming.feuille(mac: "mac-0123456789abcdef", key: key)
        #expect(name == "feuille-b017341f46451272")
        #expect(RecordNaming.feuille(mac: "mac-0123456789abcdef", key: key) == name)
        #expect(RecordNaming.feuille(mac: "mac-fedcba9876543210", key: key) != name)
        #expect(RecordNaming.feuille(mac: "mac-0123456789abcdef", key: key + "2") != name)
    }

    @Test func attenteNameIsSessionAndTurnWhenSafe() {
        let since = Date(timeIntervalSince1970: 1_700_000_000)
        let name = RecordNaming.attente(sessionID: "local_abc", turn: "tour-1", since: since)
        #expect(name == "attente-local_abc-tour-1")
        #expect(RecordNaming.attente(sessionID: "local_abc", turn: "tour-1", since: since) == name)
        #expect(RecordNaming.attente(sessionID: "local_abc", turn: "tour-2", since: since) != name)
    }

    @Test func attenteNameWithoutTurnUsesTheEndOfTheTurn() {
        let truncated = Date(timeIntervalSince1970: 1_700_000_000.123)
        #expect(RecordNaming.attente(sessionID: "local_abc", turn: nil, since: truncated) == "attente-local_abc-t1700000000123")
        // Au plus proche, pas par troncature : ,1236 s donne 124 ms.
        let rounded = Date(timeIntervalSince1970: 1_700_000_000.1236)
        #expect(RecordNaming.attente(sessionID: "local_abc", turn: nil, since: rounded) == "attente-local_abc-t1700000000124")
    }

    @Test func unsafeOrLongIdentitiesAreHashed() {
        let since = Date(timeIntervalSince1970: 1_700_000_000)
        for session in ["local_é", String(repeating: "x", count: 250)] {
            let name = RecordNaming.attente(sessionID: session, turn: "tour-1", since: since)
            #expect(name.hasPrefix("attente-h"))
            #expect(name.count == 25)
            #expect(name.unicodeScalars.allSatisfy { $0.isASCII })
            #expect(RecordNaming.attente(sessionID: session, turn: "tour-1", since: since) == name)
        }
    }
}
