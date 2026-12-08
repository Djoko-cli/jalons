import CryptoKit
import Foundation
import Testing
@testable import Jalons

private let keyID = "ABCDE12345"
private let team = "FGHIJ67890"
private let start = Date(timeIntervalSince1970: 1_700_000_000)

private func decode(_ part: Substring) -> Data? {
    var text = part.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    while text.count % 4 != 0 { text += "=" }
    return Data(base64Encoded: text)
}

private func parts(_ token: String) -> [Substring] { token.split(separator: ".", omittingEmptySubsequences: false) }

private func issuedAt(_ token: String) -> Int? {
    let pieces = parts(token)
    guard pieces.count == 3, let data = decode(pieces[1]),
          let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
    return object["iat"] as? Int
}

@MainActor @Suite struct JetonFournisseurTests {
    private let key = P256.Signing.PrivateKey()

    private func provider() -> JetonFournisseur {
        JetonFournisseur(cle: CleAPNs(idCle: keyID, privee: key), equipe: team)
    }

    @Test func theTokenIsAnES256JWTOverTheKeyIdAndTeam() throws {
        let token = try provider().jeton(maintenant: start)
        let pieces = parts(token)
        try #require(pieces.count == 3)
        let header = try #require(decode(pieces[0]).flatMap { String(data: $0, encoding: .utf8) })
        let body = try #require(decode(pieces[1]).flatMap { String(data: $0, encoding: .utf8) })
        #expect(header == #"{"alg":"ES256","kid":"\#(keyID)"}"#)
        #expect(body == #"{"iat":1700000000,"iss":"\#(team)"}"#)
        #expect(!token.contains("="))
        #expect(!token.contains("+"))
        #expect(!token.contains("/"))
        let signature = try #require(decode(pieces[2]))
        #expect(signature.count == 64)
        let message = Data("\(pieces[0]).\(pieces[1])".utf8)
        let ecdsa = try P256.Signing.ECDSASignature(rawRepresentation: signature)
        #expect(key.publicKey.isValidSignature(ecdsa, for: message))
        let other = P256.Signing.PrivateKey().publicKey
        #expect(!other.isValidSignature(ecdsa, for: message))
    }

    @Test func theTokenIsReusedForFiftyMinutes() throws {
        let provider = provider()
        let first = try provider.jeton(maintenant: start)
        #expect(try provider.jeton(maintenant: start.addingTimeInterval(1)) == first)
        #expect(try provider.jeton(maintenant: start.addingTimeInterval(2_999)) == first)
        let renewed = try provider.jeton(maintenant: start.addingTimeInterval(3_000))
        #expect(renewed != first)
        #expect(issuedAt(renewed) == 1_700_003_000)
    }

    @Test func anInvalidatedTokenIsRenewedOnlyAfterTwentyMinutes() throws {
        let provider = provider()
        let first = try provider.jeton(maintenant: start)
        provider.invalider()
        #expect(try provider.jeton(maintenant: start.addingTimeInterval(1_199)) == first)
        let renewed = try provider.jeton(maintenant: start.addingTimeInterval(1_200))
        #expect(renewed != first)
        #expect(issuedAt(renewed) == 1_700_001_200)
        // Le nouveau jeton n'est plus tenu pour périmé : il se réemploie.
        #expect(try provider.jeton(maintenant: start.addingTimeInterval(1_200 + 2_999)) == renewed)
    }

    @Test func aTokenProviderNeverShowsItsTokenOrTeam() throws {
        let provider = provider()
        let token = try provider.jeton(maintenant: start)
        let described = String(describing: provider)
        let interpolated = "\(provider)"
        var dumped = ""
        dump(provider, to: &dumped)
        for text in [described, interpolated, dumped] {
            let showsToken = text.contains(token)
            let showsTeam = text.contains(team)
            #expect(!showsToken)
            #expect(!showsTeam)
        }
        #expect(described == "JetonFournisseur")
    }
}
