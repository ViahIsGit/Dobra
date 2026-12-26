import Foundation
import Testing

@testable import Dobra

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

private final class Memory: Credentials, @unchecked Sendable {
    private let lock = NSLock()
    private var storage = [String: Data]()
    func load(_ key: String) -> Data? { lock.withLock { storage[key] } }
    func set(_ data: Data?, for key: String) { lock.withLock { storage[key] = data } }
}

private actor Mock: Transport {
    var calls: [URLRequest] = []
    var replies: [Reply]
    private var hold: Int?
    private var resume: CheckedContinuation<Void, Never>?
    init(_ replies: [Reply], hold: Int? = nil) {
        self.replies = replies
        self.hold = hold
    }
    func release() {
        resume?.resume()
        resume = nil
    }
    func send(_ request: URLRequest) async throws -> Reply {
        calls.append(request)
        guard !replies.isEmpty else { throw URLError(.notConnectedToInternet) }
        let response = replies.removeFirst()
        if hold == calls.count {
            await withCheckedContinuation { resume = $0 }
        } else {
            try await Task.sleep(for: .milliseconds(10))
        }
        return response
    }
}

@Suite("Discord sem acesso externo")
struct DiscordTests {
    let config = OAuthConfig(client: "123456789012345678")
    let user = Reply(status: 200, data: Data(#"{"id":"123456789012345678","username":"Teste"}"#.utf8))
    let refresh = Reply(
        status: 200,
        data: Data(
            #"{"access_token":"novo","refresh_token":"r2","expires_in":3600,"scope":"identify guilds"}"#.utf8))
    private func make(_ mock: Mock, expired: Bool = false) throws -> (DiscordAPI, Memory) {
        let vault = Memory()
        let item = Access(token: "t", refresh: "r", expires: expired ? .distantPast : .distantFuture)
        vault.set(try JSONEncoder().encode(item), for: "oauth")
        return (DiscordAPI(config: config, vault: vault, transport: mock), vault)
    }

    @Test func links() {
        let id = config.client
        let valid = "https://discord.com/channels/\(id)/\(id)/\(id)"
        #expect(Bookmark(valid, title: "", note: "")?.server == id)
        #expect(Bookmark("https://discord.com/channels/@me/\(id)/\(id)", title: "", note: "") != nil)
        for invalid in [
            "http://discord.com", "https://discord.com.example.org", "https://discord.com@outside.com",
            "https://user@discord.com", "https://discord.com:443", "https://discord.com%2f",
            "https://dіscord.com",
        ] {
            #expect(
                Bookmark(
                    valid.replacingOccurrences(of: "https://discord.com", with: invalid), title: "", note: "")
                    == nil)
        }
        for suffix in ["/", "?x=1", "#x", "%2f..", "/../../", "a"] {
            #expect(Bookmark(valid + suffix, title: "", note: "") == nil)
        }
    }
    @Test func callbacks() throws {
        #expect(config.redirect == "discord-123456789012345678:/authorize/callback")
        let good = config.redirect + "?state=s&code=abc&iss=https%3A%2F%2Fdiscord.com"
        let result = try config.validate(URL(string: good)!, state: "s")
        #expect(result == "abc")
        for invalid in [
            good + "&state=s", good + "&code=b", good + "#fragment",
            good.replacingOccurrences(of: "state=s", with: "state=c"),
            good.replacingOccurrences(of: "authorize/", with: "authorize.fake/"),
            good.replacingOccurrences(of: "discord.com", with: "example.org"),
        ] {
            #expect(throws: DiscordError.callback) { try config.validate(URL(string: invalid)!, state: "s") }
        }
        let auth = try config.authorize(state: "s", challenge: "pkce", notice: false)
        #expect(auth.absoluteString.contains("identify%20guilds"))
        #expect(!auth.absoluteString.contains("webhook"))
        #expect(auth.absoluteString.contains("code_challenge_method=S256"))
    }
    @Test func concurrentRenewal() async throws {
        let mock = Mock([refresh, user, user])
        let (api, vault) = try make(mock, expired: true)
        async let one = api.profile()
        async let two = api.profile()
        let names = try await [one.username, two.username]
        #expect(names == ["Teste", "Teste"])
        let calls = await mock.calls
        #expect(calls.filter { $0.httpMethod == "POST" }.count == 1)
        #expect(calls.last?.value(forHTTPHeaderField: "Authorization") == "Bearer novo")
        try await api.logout()
        #expect(vault.load("oauth") == nil)
    }
    @Test func unauthorized() async throws {
        let mock = Mock([Reply(status: 401, data: Data()), refresh, user, Reply(status: 403, data: Data())])
        let (api, _) = try make(mock)
        let name = try await api.profile().username
        #expect(name == "Teste")
        await #expect(throws: DiscordError.denied) { try await api.guilds() }
        await #expect(throws: DiscordError.network) { try await api.profile() }
    }
    @Test func rateLimit() async throws {
        let mock = Mock([Reply(status: 429, data: Data(), after: 65)])
        let (api, _) = try make(mock)
        await #expect(throws: DiscordError.wait(65)) { try await api.profile() }
        await #expect(throws: DiscordError.self) { try await api.profile() }
        #expect(await mock.calls.count == 1)
    }
    @Test func pagination() async throws {
        let page = (0..<200).map { Guild(id: String(100_000_000_000_000_000 + $0), name: "Teste") }
        let mock = Mock([
            Reply(status: 200, data: try JSONEncoder().encode(page)),
            Reply(status: 200, data: try JSONEncoder().encode([page[0]])),
        ])
        let (api, _) = try make(mock)
        let guilds = try await api.guilds()
        #expect(guilds.count == 200)
        #expect(await mock.calls.last?.url?.query?.contains("after=100000000000000199") == true)
    }
    @Test func webhook() async throws {
        let mock = Mock([Reply(status: 200, data: Data(#"{"id":"1"}"#.utf8))])
        let (api, vault) = try make(mock)
        vault.set(
            try JSONEncoder().encode(
                Hook(
                    id: config.client, token: "simulado", channel_id: config.client, guild_id: nil,
                    name: "Avisos")), for: "webhook")
        try await api.publish("@everyone", expected: config.client)
        let requests = await mock.calls
        let first = try #require(requests.first)
        #expect(first.url?.query == "wait=true")
        let body = try JSONSerialization.jsonObject(with: first.httpBody!) as? [String: Any]
        let mentions = body?["allowed_mentions"] as? [String: [String]]
        #expect(mentions?["parse"] == [])
        await #expect(throws: DiscordError.uncertain) {
            try await api.publish("Outro", expected: config.client)
        }
        #expect(await mock.calls.count == 2)
        try await api.logout()
        #expect(vault.load("webhook") == nil)
    }
}

extension DiscordTests {
    @Test func publicClient() async throws {
        let mock = Mock([refresh])
        let vault = Memory()
        let api = DiscordAPI(config: config, vault: vault, transport: mock)
        try await api.login(code: "teste+&", verifier: "verificador", notice: false)
        let requests = await mock.calls
        let post = try #require(requests.first)
        let body = String(decoding: post.httpBody!, as: UTF8.self)
        #expect(body.contains("code_verifier=verificador"))
        #expect(body.contains("code=teste%2B%26"))
        #expect(!body.contains("client_secret"))
        #expect(vault.load("oauth") != nil)
        #expect(vault.load("webhook") == nil)
    }
    @Test func cancelledSession() async throws {
        let mock = Mock([refresh, user], hold: 1)
        let (api, vault) = try make(mock, expired: true)
        let operation = Task { try await api.profile() }
        while await mock.calls.isEmpty { await Task.yield() }
        try await api.logout()
        await mock.release()
        do {
            _ = try await operation.value
            Issue.record("Uma resposta antiga sobreviveu à saída.")
        } catch {
            #expect(error is CancellationError)
        }
        #expect(vault.load("oauth") == nil)
    }
    @Test func separateConsent() async throws {
        let json =
            #"{"access_token":"acesso","expires_in":2000,"scope":"webhook.incoming","webhook":{"id":"123456789012345678","channel_id":"234567890123456789","token":"simulado","name":"Equipe"}}"#
        let mock = Mock(
            [Reply(status: 200, data: Data(json.utf8)), Reply(status: 200, data: Data(#"{"id":"2"}"#.utf8))],
            hold: 2)
        let (api, vault) = try make(mock)
        let original = vault.load("oauth")
        try await api.login(code: "exemplo", verifier: "verificador", notice: true)
        #expect(vault.load("oauth") == original)
        let first = Task { try await api.publish("Uma vez", expected: config.client) }
        while await mock.calls.count < 2 { await Task.yield() }
        await #expect(throws: DiscordError.busy) { try await api.publish("Uma vez", expected: config.client) }
        await mock.release()
        try await first.value
        #expect(await mock.calls.count == 2)
    }
}
