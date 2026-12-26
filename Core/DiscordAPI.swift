import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

struct Reply: Sendable {
    let status: Int
    let data: Data
    var after: Double?
}
protocol Transport: Sendable {
    func send(_ request: URLRequest) async throws -> Reply
}
final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}
struct HTTP: Transport {
    private let session: URLSession
    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 22
        session = URLSession(configuration: configuration, delegate: NoRedirect(), delegateQueue: nil)
    }
    func send(_ request: URLRequest) async throws -> Reply {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw DiscordError.response }
        return Reply(
            status: http.statusCode, data: data,
            after: http.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init))
    }
}

actor DiscordAPI: ConversationService {
    nonisolated let features: Set<Feature> = [.servers, .saved, .notice]
    nonisolated let config: OAuthConfig
    private let vault: any Credentials
    private let transport: any Transport
    private var renewal: Task<Access, Error>?
    private var generation = UUID()
    private var pausedUntil = Date.distantPast
    private var publishing = false
    private let base = "https://discord.com/api/v10"
    init(config: OAuthConfig, vault: any Credentials, transport: any Transport = HTTP()) {
        self.config = config
        self.vault = vault
        self.transport = transport
    }
    private func read<T: Decodable>(_ type: T.Type, key: String) throws -> T? {
        guard let data = try vault.load(key) else { return nil }
        guard let value = try? JSONDecoder().decode(T.self, from: data) else { throw DiscordError.vault }
        return value
    }
    func hook() throws -> Hook? { try read(Hook.self, key: "webhook") }
    func logout() throws {
        generation = UUID()
        renewal?.cancel()
        renewal = nil
        try vault.set(nil, for: "webhook")
        try vault.set(nil, for: "oauth")
    }
    private func check(_ session: UUID) throws {
        try Task.checkCancellation()
        if generation != session { throw CancellationError() }
    }
    private func perform(_ request: URLRequest, posting: Bool = false) async throws -> Data {
        let session = generation
        try check(session)
        let wait = pausedUntil.timeIntervalSinceNow
        if wait > 0 { throw DiscordError.wait(Int(min(ceil(wait), 1e12))) }
        let reply: Reply
        do { reply = try await transport.send(request) } catch {
            try check(session)
            throw posting ? DiscordError.uncertain : DiscordError.network
        }
        try check(session)
        switch reply.status {
        case 200..<300: return reply.data
        case 401: throw DiscordError.expired
        case 403: throw DiscordError.denied
        case 429:
            struct Delay: Decodable { let retry_after: Double }
            let delay = try? JSONDecoder().decode(Delay.self, from: reply.data)
            let seconds = max(1, reply.after ?? 0, delay?.retry_after ?? 0)
            pausedUntil = max(pausedUntil, Date.now.addingTimeInterval(seconds))
            throw DiscordError.wait(Int(min(ceil(seconds), 1e12)))
        case 400 where request.url?.lastPathComponent == "token": throw DiscordError.expired
        default: throw posting ? DiscordError.uncertain : DiscordError.response
        }
    }
    private func exchange(_ fields: [String: String]) async throws -> TokenResponse {
        guard config.valid else { throw DiscordError.configuration }
        var request = URLRequest(url: URL(string: "https://discord.com/api/oauth2/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let values = fields.merging(["client_id": config.client]) { _, v in v }
        request.httpBody = Data(
            values.map { name, value in
                name + "=" + (value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
            }.joined(separator: "&").utf8)
        let data = try await perform(request)
        guard let result = try? JSONDecoder().decode(TokenResponse.self, from: data) else {
            throw DiscordError.response
        }
        return result
    }
    func login(code: String, verifier: String, notice: Bool) async throws {
        let session = generation
        let result = try await exchange([
            "grant_type": "authorization_code", "code": code,
            "code_verifier": verifier, "redirect_uri": config.redirect,
        ])
        try check(session)
        if notice {
            guard result.scope.split(separator: " ").contains("webhook.incoming"), let hook = result.webhook,
                OAuthConfig.snowflake(hook.id), OAuthConfig.snowflake(hook.channel_id), !hook.token.isEmpty
            else { throw DiscordError.denied }
            try vault.set(JSONEncoder().encode(hook), for: "webhook")
        } else {
            let access = try result.access()
            try logout()
            try vault.set(JSONEncoder().encode(access), for: "oauth")
        }
    }

    private func authorized(rejected: String? = nil) async throws -> Access {
        guard let current = try read(Access.self, key: "oauth") else { throw DiscordError.expired }
        if !current.needsRenewal(at: .now), current.token != rejected { return current }
        if let renewal { return try await renewal.value }
        let session = generation
        let task = Task<Access, Error> {
            let result = try await self.exchange([
                "grant_type": "refresh_token", "refresh_token": current.refresh,
            ])
            try self.check(session)
            let fresh = try result.access(previous: current)
            try self.vault.set(JSONEncoder().encode(fresh), for: "oauth")
            return fresh
        }
        renewal = task
        defer { if session == generation { renewal = nil } }
        return try await task.value
    }
    private func get<T: Decodable>(_ path: String, as: T.Type) async throws -> T {
        let session = generation
        var access = try await authorized()
        var request = URLRequest(url: URL(string: base + path)!)
        for attempt in 0...1 {
            try check(session)
            request.setValue("Bearer " + access.token, forHTTPHeaderField: "Authorization")
            do {
                let data = try await perform(request)
                guard let result = try? JSONDecoder().decode(T.self, from: data) else {
                    throw DiscordError.response
                }
                return result
            } catch DiscordError.expired where attempt == 0 {
                try check(session)
                access = try await authorized(rejected: access.token)
            }
        }
        throw DiscordError.expired
    }
    func profile() async throws -> Identity {
        let item = try await get("/users/@me", as: Identity.self)
        guard OAuthConfig.snowflake(item.id) else { throw DiscordError.response }
        return item
    }
    func guilds() async throws -> [Guild] {
        var result: [Guild] = []
        var after = ""
        var pages = Set<String>()
        let session = generation
        repeat {
            try check(session)
            let page = try await get("/users/@me/guilds?limit=200" + after, as: [Guild].self)
            result += page
            guard page.count == 200, let next = page.last?.id else { break }
            guard OAuthConfig.snowflake(next), pages.insert(next).inserted else { throw DiscordError.response }
            after = "&after=" + next
        } while true
        return result.unique()
    }
    func publish(_ text: String, expected: String) async throws {
        guard !publishing else { throw DiscordError.busy }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, text.utf16.count <= 2000,
            let hook = try hook(), hook.id == expected, OAuthConfig.snowflake(hook.id),
            hook.token.range(of: "^[A-Za-z0-9._-]+$", options: .regularExpression) != nil,
            let url = URL(string: base + "/webhooks/\(hook.id)/\(hook.token)?wait=true")
        else { throw DiscordError.denied }
        publishing = true
        defer { publishing = false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "content": text, "allowed_mentions": ["parse": [String]()],
        ])
        let data = try await perform(request, posting: true)
        struct Receipt: Decodable { let id: String }
        guard let receipt = try? JSONDecoder().decode(Receipt.self, from: data), !receipt.id.isEmpty else {
            throw DiscordError.uncertain
        }
    }
}
