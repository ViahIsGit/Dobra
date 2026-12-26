import Foundation

struct Identity: Codable, Sendable {
    let id: String
    let username: String
    let global_name: String?
    var title: String { global_name ?? username }
}

struct Guild: Codable, Identifiable, Sendable {
    let id: String
    let name: String
}

struct Hook: Codable, Sendable {
    let id: String
    let token: String
    let channel_id: String
    let guild_id: String?
    let name: String?
}

struct Access: Codable, Sendable, Equatable {
    let token: String
    let refresh: String
    let expires: Date
    func needsRenewal(at now: Date) -> Bool { expires.timeIntervalSince(now) <= 60 }
}
struct TokenResponse: Decodable, Sendable {
    let access_token: String
    let refresh_token: String?
    let expires_in: Double
    let scope: String
    let webhook: Hook?
    func access(previous: Access? = nil) throws -> Access {
        guard !access_token.isEmpty, let refresh = refresh_token ?? previous?.refresh, !refresh.isEmpty,
            Set(scope.split(separator: " ")).isSuperset(of: ["identify", "guilds"])
        else { throw DiscordError.denied }
        return Access(token: access_token, refresh: refresh, expires: Date.now.addingTimeInterval(expires_in))
    }
}

enum DiscordError: Error, LocalizedError, Equatable {
    case configuration, callback, expired, denied, cancelled, network, response, vault, uncertain, busy
    case wait(Int)
    var errorDescription: String? {
        switch self {
        case .configuration:
            "Para conectar, configure o ID do aplicativo e o retorno OAuth em Config/Local.xcconfig e no portal do Discord."
        case .callback: "O retorno do Discord não corresponde a esta tentativa. Conecte novamente."
        case .expired: "Sua sessão expirou. Conecte novamente."
        case .denied: "O Discord não permitiu esta ação. Verifique as permissões."
        case .cancelled: "Conexão cancelada."
        case .network: "Sem conexão com o Discord. Verifique sua rede."
        case .response: "O Discord enviou uma resposta inesperada."
        case .vault:
            "Não foi possível acessar as credenciais protegidas. Desbloqueie o aparelho e tente novamente."
        case .uncertain: "Não foi possível confirmar a publicação. Confira o canal antes de publicar novamente."
        case .busy: "Já há uma publicação em andamento."
        case .wait(let seconds): "Limite do Discord. Aguarde \(seconds) s e tente novamente."
        }
    }
}

struct OAuthConfig: Sendable {
    let client: String
    var redirect: String { "discord-\(client):/authorize/callback" }
    var valid: Bool { Self.snowflake(client) }
    static func snowflake(_ value: String) -> Bool {
        guard (15...20).contains(value.count), value.first != "0", UInt64(value) != nil else { return false }
        return value.utf8.allSatisfy { (48...57).contains($0) }
    }
    func validate(_ callback: URL, state: String) throws -> String {
        guard valid, !state.isEmpty, let parts = URLComponents(url: callback, resolvingAgainstBaseURL: false),
            parts.fragment == nil,
            callback.absoluteString.split(separator: "?", maxSplits: 1).first == Substring(redirect),
            let items = parts.queryItems, Set(items.map(\.name)).count == items.count
        else { throw DiscordError.callback }
        func field(_ key: String) -> String? { items.first { $0.name == key }?.value }
        guard field("state") == state, field("iss") == "https://discord.com" else {
            throw DiscordError.callback
        }
        if field("error") != nil { throw DiscordError.denied }
        guard let code = field("code"), !code.isEmpty else { throw DiscordError.callback }
        return code
    }
    func authorize(state: String, challenge: String, notice: Bool) throws -> URL {
        guard valid else { throw DiscordError.configuration }
        var url = URLComponents(string: "https://discord.com/oauth2/authorize")!
        url.queryItems = [
            "client_id": client, "redirect_uri": redirect, "response_type": "code",
            "scope": notice ? "webhook.incoming" : "identify guilds", "prompt": "consent",
            "state": state, "code_challenge": challenge, "code_challenge_method": "S256",
        ]
        .map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let result = url.url else { throw DiscordError.configuration }
        return result
    }
}

struct Bookmark: Codable, Identifiable, Sendable {
    let id: UUID
    let address: String
    let server: String
    var title: String
    var note: String
    init?(_ address: String, title: String, note: String) {
        let fields = address.components(separatedBy: "/")
        guard fields.count == 7, Array(fields.prefix(4)) == ["https:", "", "discord.com", "channels"],
            fields[4] == "@me" || OAuthConfig.snowflake(fields[4]),
            fields[5...].allSatisfy(OAuthConfig.snowflake), URL(string: address)?.absoluteString == address
        else { return nil }
        id = UUID()
        self.address = address
        server = fields[4]
        self.title = title.isEmpty ? "Mensagem \(fields[6])" : title
        self.note = note
    }
}

protocol Credentials: Sendable {
    func load(_ key: String) throws -> Data?
    func set(_ data: Data?, for key: String) throws
}
