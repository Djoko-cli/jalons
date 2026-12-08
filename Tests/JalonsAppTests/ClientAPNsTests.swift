import Foundation
import JalonsCore
import JalonsSnapshot
import Testing
@testable import Jalons

// Le client sans réseau : un `URLProtocol` de substitution sur une configuration éphémère. Le seul test qui touche une
// vraie session vise un port fermé de la machine locale.

private let token = "0123456789abcdef0123456789abcdef"

private struct Received: Sendable {
    let url: URL?
    let method: String?
    let headers: [String: String]
    let body: Data
}

private final class Registry: @unchecked Sendable {
    private let lock = NSLock()
    private var received: [Received] = []
    private var status = 200
    private var payload = Data()

    func reset(status: Int, payload: Data) {
        lock.lock(); defer { lock.unlock() }
        received = []
        self.status = status
        self.payload = payload
    }
    func record(_ item: Received) { lock.lock(); received.append(item); lock.unlock() }
    var all: [Received] { lock.lock(); defer { lock.unlock() }; return received }
    var answer: (Int, Data) { lock.lock(); defer { lock.unlock() }; return (status, payload) }
}

private let registry = Registry()

private final class StubProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        var body = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var buffer = [UInt8](repeating: 0, count: 1_024)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                body.append(buffer, count: count)
            }
            stream.close()
        }
        registry.record(Received(url: request.url, method: request.httpMethod,
                                 headers: request.allHTTPHeaderFields ?? [:], body: body))
        let (status, payload) = registry.answer
        let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/2", headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: payload)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private func stubbed(status: Int = 200, payload: String = "") -> ClientAPNs {
    registry.reset(status: status, payload: Data(payload.utf8))
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [StubProtocol.self]
    return ClientAPNs(configuration: configuration, hotes: [.development: URL(string: "https://apns-essai.test")!,
                                                              .production: URL(string: "https://apns-prod-essai.test")!])
}

private func contains(_ text: String, _ secret: String) -> Bool { text.contains(secret) }

@Suite(.serialized) struct ClientAPNsTests {
    @Test func theRequestGoesToTheDevicePathWithTheHeaders() async throws {
        let client = stubbed()
        let body = Data(#"{"aps":{"event":"update"}}"#.utf8)
        let headers = ["authorization": "bearer jwt-d-essai", "apns-push-type": "liveactivity",
                       "apns-topic": "sujet.essai", "apns-priority": "10"]
        let answer = await client.envoyer(jeton: token, corps: body, enTetes: headers, environnement: .development)
        #expect(answer == .acceptee)
        let sent = try #require(registry.all.first)
        #expect(registry.all.count == 1)
        #expect(sent.method == "POST")
        #expect(sent.url?.host == "apns-essai.test")
        #expect(sent.url?.path == "/3/device/\(token)")
        #expect(sent.body == body)
        for (name, value) in headers {
            let found = sent.headers.first { $0.key.lowercased() == name }?.value
            #expect(found == value, "en-tête \(name)")
        }
        // L'autre environnement va vers son hôte.
        _ = await client.envoyer(jeton: token, corps: body, enTetes: headers, environnement: .production)
        #expect(registry.all.last?.url?.host == "apns-prod-essai.test")
    }

    @Test func aResponseIsClassedByStatusAndReason() async {
        var client = stubbed(status: 410, payload: #"{"reason":"Unregistered"}"#)
        #expect(await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .development)
                == .jetonInvalide("Unregistered"))
        client = stubbed(status: 403, payload: #"{"reason":"ExpiredProviderToken"}"#)
        #expect(await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .development)
                == .authentification("ExpiredProviderToken"))
        client = stubbed(status: 200)
        #expect(await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .development)
                == .acceptee)
    }

    @Test func anUnreadableBodyClassesByStatusAlone() async {
        var client = stubbed(status: 503, payload: "<html>pas du JSON</html>")
        #expect(await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .development)
                == .passagere(""))
        client = stubbed(status: 410, payload: "")
        #expect(await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .development)
                == .jetonInvalide(""))
        client = stubbed(status: 403, payload: #"{"autre":1}"#)
        #expect(await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .development)
                == .cle(""))
    }

    @Test func aTokenThatIsNotHexIsNeverSent() async {
        let client = stubbed()
        for bad in ["", "ABCDEF", "xyz", "ab/../cd", "abc\n", "0123 4567", "abcdef?x=1", "é0"] {
            let answer = await client.envoyer(jeton: bad, corps: Data(), enTetes: [:], environnement: .development)
            #expect(answer == .definitive("jeton"), "forme refusée de \(bad.count) caractères")
        }
        #expect(registry.all.isEmpty)
        // Le témoin : un jeton hexadécimal, lui, part.
        let answer = await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .development)
        #expect(answer == .acceptee)
        #expect(registry.all.count == 1)
    }

    @Test func renewingTheConnectionUsesANewSession() async {
        let client = stubbed()
        let before = client.sessionActuelle
        #expect(client.sessionActuelle === before)
        client.renouvelerConnexion()
        let after = client.sessionActuelle
        #expect(after !== before)
        let answer = await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .development)
        #expect(answer == .acceptee)
        #expect(registry.all.count == 1)
    }

    @Test func renewingTheConnectionDuringSendsNeverCrashes() async {
        let client = stubbed()
        for _ in 0 ..< 20 {
            let answers = await withTaskGroup(of: ReponseAPNs?.self) { group in
                for _ in 0 ..< 10 {
                    group.addTask { await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .development) }
                    group.addTask { client.renouvelerConnexion(); return nil }
                }
                var all: [ReponseAPNs] = []
                for await answer in group { if let answer { all.append(answer) } }
                return all
            }
            #expect(answers.count == 10)
            #expect(answers.allSatisfy { $0 == .acceptee })
        }
    }

    @Test func aMissingHostNeverFallsBackToApple() async {
        registry.reset(status: 200, payload: Data())
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubProtocol.self]
        let client = ClientAPNs(configuration: configuration, hotes: [.development: URL(string: "https://apns-essai.test")!])
        let answer = await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .production)
        #expect(answer == .definitive("HoteAbsent"))
        #expect(registry.all.isEmpty)
    }

    @Test func aTransportFailureNeverQuotesTheToken() async {
        let client = ClientAPNs(hotes: [.development: URL(string: "https://127.0.0.1:1")!], delai: 5)
        let answer = await client.envoyer(jeton: token, corps: Data(), enTetes: [:], environnement: .development)
        guard case .transport(let code) = answer else {
            Issue.record("réponse attendue : transport")
            return
        }
        #expect((-3_000 ... -995).contains(code), "code URLError attendu")
        let described = contains(String(describing: answer), token)
        let journal = contains(answer.texteJournal, token)
        #expect(!described)
        #expect(!journal)
        // Le témoin : la même recherche trouve le jeton dans une chaîne qui le contient.
        let control = "https://127.0.0.1:1/3/device/\(token)"
        #expect(contains(control, token))
        #expect(contains("classe=transport \(control)", token))
    }
}
