import CryptoKit
import Foundation
import Security
import Testing
@testable import Jalons

// La clé APNs : seules des clés créées par le test, écrites dans des dossiers temporaires neufs. Aucun test n'affiche
// ce qu'il cherche : les recherches de fuite passent par un booléen.

private let keyID = "ABCDE12345"

private func withFolder(mode: Int = 0o700, _ body: (URL) throws -> Void) throws {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("cle-apns-test-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
    try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path)
    defer { try? FileManager.default.removeItem(at: url) }
    try body(url)
}

@discardableResult
private func write(_ content: String, in folder: URL, named name: String = "AuthKey_\(keyID).p8",
                   mode: Int = 0o600) throws -> URL {
    let file = folder.appendingPathComponent(name)
    try Data(content.utf8).write(to: file)
    try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: file.path)
    return file
}

@discardableResult
private func writeKey(_ key: P256.Signing.PrivateKey = P256.Signing.PrivateKey(), in folder: URL,
                      named name: String = "AuthKey_\(keyID).p8", mode: Int = 0o600) throws -> URL {
    try write(key.pemRepresentation, in: folder, named: name, mode: mode)
}

/// Pose une entrée d'ACL étendue sur un fichier du test, par l'outil du système.
private func addACL(_ entry: String, to file: URL) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/chmod")
    process.arguments = ["+a", entry, file.path]
    try process.run()
    process.waitUntilExit()
    try #require(process.terminationStatus == 0, "chmod +a a échoué")
}

private func problem(_ result: Result<CleAPNs, ProblemeCle>) -> ProblemeCle? {
    if case .failure(let problem) = result { return problem }
    return nil
}

private func loaded(_ result: Result<CleAPNs, ProblemeCle>) -> CleAPNs? {
    if case .success(let key) = result { return key }
    return nil
}

@Suite struct CleAPNsTests {
    /// M4 (constat) : sans ACL, le système rend nil avec `errno` à `ENOENT` (valeur lue sur un vrai fichier neuf).
    @Test func aFileWithoutACLReportsENOENT() throws {
        try withFolder { folder in
            let file = try writeKey(in: folder)
            errno = 0
            let acl = acl_get_link_np(file.path, ACL_TYPE_EXTENDED)
            let code = errno
            #expect(acl == nil)
            #expect(code == ENOENT, "errno constaté : \(code)")
        }
    }

    /// M4 : une ACL illisible ne passe pas pour absente ; seuls `ENOENT` et `ENOTSUP` disent « aucune ACL ».
    @Test func anUnreadableACLIsRefusedUnlessTheFileHasNone() throws {
        let cas: [(Int32, Bool)] = [(ENOMEM, true), (EIO, true), (0, true), (ENOENT, false), (ENOTSUP, false)]
        for (code, refusee) in cas {
            try withFolder { folder in
                try writeKey(in: folder)
                let resultat = CleAPNs.charger(dossier: folder, lireAcl: { _ in errno = code; return nil })
                if refusee {
                    #expect(problem(resultat) == .droits, "errno \(code) : refusée")
                } else {
                    #expect(loaded(resultat) != nil, "errno \(code) : lue")
                }
            }
        }
    }

    @Test func anExtendedACLGrantingOthersIsRefusedLikeALooseMode() throws {
        try withFolder { folder in
            let file = try writeKey(in: folder)
            try addACL("everyone allow read,write", to: file)
            #expect(problem(CleAPNs.charger(dossier: folder)) == .droits)
        }
    }

    @Test func aDenyOnlyACLDoesNotRefuseTheKey() throws {
        try withFolder { folder in
            let file = try writeKey(in: folder)
            try addACL("everyone deny delete", to: file)
            #expect(loaded(CleAPNs.charger(dossier: folder)) != nil)
        }
    }

    @Test func aSingleKeyWithMode600Loads() throws {
        try withFolder { folder in
            let original = P256.Signing.PrivateKey()
            let file = try writeKey(original, in: folder, mode: 0o600)
            let key = try #require(loaded(CleAPNs.charger(dossier: folder)))
            #expect(key.idCle == keyID)
            #expect(key.privee.publicKey.rawRepresentation == original.publicKey.rawRepresentation)
            let modified = try #require(
                try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date)
            let stamp = try #require(key.empreinteFichier)
            #expect(abs(stamp.timeIntervalSince(modified)) < 1)
        }
    }

    @Test func aKeyWithMode400Loads() throws {
        try withFolder { folder in
            try writeKey(in: folder, mode: 0o400)
            let key = try #require(loaded(CleAPNs.charger(dossier: folder)))
            #expect(key.idCle == keyID)
        }
    }

    @Test func aChangedFileIsReadAgainAtTheNextCall() throws {
        try withFolder { folder in
            let first = P256.Signing.PrivateKey()
            let second = P256.Signing.PrivateKey()
            try writeKey(first, in: folder)
            let one = try #require(loaded(CleAPNs.charger(dossier: folder)))
            try writeKey(second, in: folder)
            let two = try #require(loaded(CleAPNs.charger(dossier: folder)))
            #expect(one.privee.publicKey.rawRepresentation == first.publicKey.rawRepresentation)
            #expect(two.privee.publicKey.rawRepresentation == second.publicKey.rawRepresentation)
        }
    }

    @Test func noKeyIsAbsent() throws {
        try withFolder { folder in
            #expect(problem(CleAPNs.charger(dossier: folder)) == .absente)
            let missing = folder.appendingPathComponent("inexistant", isDirectory: true)
            #expect(problem(CleAPNs.charger(dossier: missing)) == .absente)
            try writeKey(in: folder)
            #expect(loaded(CleAPNs.charger(dossier: folder)) != nil)
        }
    }

    @Test func twoKeysAreRefused() throws {
        try withFolder { folder in
            try writeKey(in: folder, named: "AuthKey_ABCDE12345.p8")
            #expect(loaded(CleAPNs.charger(dossier: folder)) != nil)
            try writeKey(in: folder, named: "AuthKey_FGHIJ67890.p8")
            #expect(problem(CleAPNs.charger(dossier: folder)) == .plusieurs(2))
        }
    }

    @Test func aKeyReadableByOthersIsRefused() throws {
        for mode in [0o644, 0o640, 0o604, 0o660] {
            try withFolder { folder in
                try writeKey(in: folder, mode: mode)
                #expect(problem(CleAPNs.charger(dossier: folder)) == .droits, "mode \(String(mode, radix: 8))")
            }
        }
        try withFolder { folder in
            try writeKey(in: folder, mode: 0o600)
            #expect(loaded(CleAPNs.charger(dossier: folder)) != nil)
        }
    }

    @Test func aKeyThatIsASymbolicLinkIsRefused() throws {
        try withFolder { dehors in
            let cible = try writeKey(in: dehors, named: "cible.p8", mode: 0o600)
            try withFolder { folder in
                let lien = folder.appendingPathComponent("AuthKey_\(keyID).p8")
                try FileManager.default.createSymbolicLink(at: lien, withDestinationURL: cible)
                // le lien mène bien à un fichier en 600 : seul le lien explique le refus
                var infos = stat()
                #expect(stat(lien.path, &infos) == 0)
                #expect(Int(infos.st_mode & 0o777) == 0o600)
                #expect(problem(CleAPNs.charger(dossier: folder)) == .droits)
            }
            // le témoin : le même fichier, posé en vrai fichier en 600 dans le dossier, se charge
            try withFolder { folder in
                let original = try Data(contentsOf: cible)
                try write(String(decoding: original, as: UTF8.self), in: folder, mode: 0o600)
                #expect(loaded(CleAPNs.charger(dossier: folder)) != nil)
            }
        }
    }

    @Test func aSymbolicLinkWithTheModeOfAKeyIsRefused() throws {
        try withFolder { dehors in
            let cible = try writeKey(in: dehors, named: "cible.p8", mode: 0o600)
            try withFolder { folder in
                let lien = folder.appendingPathComponent("AuthKey_\(keyID).p8")
                try FileManager.default.createSymbolicLink(at: lien, withDestinationURL: cible)
                // le lien lui-même passe en 600 : les droits ne le refusent plus, seul le contrôle du type le refuse
                #expect(lchmod(lien.path, 0o600) == 0)
                var infos = stat()
                #expect(lstat(lien.path, &infos) == 0)
                #expect(infos.st_mode & S_IFMT == S_IFLNK)
                #expect(Int(infos.st_mode & 0o777) == 0o600)
                #expect(problem(CleAPNs.charger(dossier: folder)) == .droits)
            }
        }
    }

    @Test func aFolderOpenToOthersIsRefused() throws {
        for mode in [0o755, 0o750, 0o705] {
            try withFolder(mode: mode) { folder in
                try writeKey(in: folder, mode: 0o600)
                #expect(problem(CleAPNs.charger(dossier: folder)) == .droits, "mode \(String(mode, radix: 8))")
            }
        }
        try withFolder(mode: 0o700) { folder in
            try writeKey(in: folder, mode: 0o600)
            #expect(loaded(CleAPNs.charger(dossier: folder)) != nil)
        }
    }

    @Test func aFileNamedOtherwiseIsIgnored() throws {
        try withFolder { folder in
            for name in ["AuthKey.p8", "cle.p8", "AuthKey_abc.p8", "AuthKey_abcde12345.p8", "AuthKey_ABCDE12345.pem",
                         "AuthKey_ABCDE123456.p8", "AuthKey_ABCDE1234.p8", "xAuthKey_ABCDE12345.p8"] {
                try writeKey(in: folder, named: name)
            }
            #expect(problem(CleAPNs.charger(dossier: folder)) == .absente)
            try writeKey(in: folder, named: "AuthKey_0123456789.p8")
            let key = try #require(loaded(CleAPNs.charger(dossier: folder)))
            #expect(key.idCle == "0123456789")
        }
    }

    @Test func aKeyThatIsNotPEMIsUnreadable() throws {
        try withFolder { folder in
            try write("ceci n'est pas une clé", in: folder)
            #expect(problem(CleAPNs.charger(dossier: folder)) == .illisible)
            try write("-----BEGIN PRIVATE KEY-----\nAAAAAAAA\n-----END PRIVATE KEY-----\n", in: folder)
            #expect(problem(CleAPNs.charger(dossier: folder)) == .illisible)
            try write(P256.Signing.PrivateKey().pemRepresentation, in: folder)
            #expect(loaded(CleAPNs.charger(dossier: folder)) != nil)
        }
    }

    @Test func aKeyOfAnotherCurveIsUnreadable() throws {
        try withFolder { folder in
            try write(P384.Signing.PrivateKey().pemRepresentation, in: folder)
            #expect(problem(CleAPNs.charger(dossier: folder)) == .illisible)
        }
    }

    @Test func neitherDescriptionNorDumpShowsTheKey() throws {
        try withFolder { folder in
            let file = try writeKey(in: folder)
            let pem = try String(contentsOf: file, encoding: .utf8)
            let witness = pem.contains("-----BEGIN")
            #expect(witness)
            let bodyLines = pem.split(separator: "\n").map(String.init).filter { !$0.hasPrefix("-----") }
            #expect(!bodyLines.isEmpty)
            let key = try #require(loaded(CleAPNs.charger(dossier: folder)))
            var dumped = ""
            dump(key, to: &dumped)
            let texts = [String(describing: key), String(reflecting: key), "\(key)", dumped]
            #expect(String(describing: key) == "CleAPNs")
            for text in texts {
                let showsID = text.contains(keyID)
                let showsHeader = text.contains("-----BEGIN")
                let showsLine = bodyLines.contains { text.contains($0) }
                #expect(!showsID)
                #expect(!showsHeader)
                #expect(!showsLine)
            }
            // Le témoin : la même recherche trouve ce qu'elle cherche dans un texte qui le contient.
            let control = "x \(keyID) \(pem) y"
            #expect(control.contains(keyID))
            #expect(bodyLines.contains { control.contains($0) })
        }
    }

    @Test func theTeamIsReadFromTheSigningInformation() {
        let team = kSecCodeInfoTeamIdentifier as String
        #expect(EquipeSignature.equipe(infos: [team: "ABCDE12345"]) == "ABCDE12345")
        #expect(EquipeSignature.equipe(infos: [team: "0123456789"]) == "0123456789")
        #expect(EquipeSignature.equipe(infos: [:]) == nil)
        for bad in ["", "ABCDE1234", "ABCDE123456", "abcde12345", "ABCDE-2345", "ABCDE 2345", "ABCDE12345\n"] {
            #expect(EquipeSignature.equipe(infos: [team: bad]) == nil, "forme refusée de \(bad.count) caractères")
        }
        #expect(EquipeSignature.equipe(infos: [team: 42]) == nil)
    }
}
