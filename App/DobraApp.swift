import SwiftUI

@MainActor @Observable
final class Portal {
    let api: DiscordAPI
    let auth = Authorization()
    var studio: Studio?
    var user: Identity?
    var guilds: [Guild] = []
    var bookmarks: [Bookmark] = []
    var hook: Hook?
    var busy = false
    var error: String?
    var demoFailure = false
    var connectedFailure = false
    @ObservationIgnored private var job: Task<Void, Never>?
    @ObservationIgnored private var run = UUID()
    @ObservationIgnored private var started = false
    private let root = URL.applicationSupportDirectory
    private var data: URL { root.appending(path: "demo.json") }
    init() {
        let client = Bundle.main.object(forInfoDictionaryKey: "DiscordClientID") as? String ?? ""
        api = DiscordAPI(config: OAuthConfig(client: client), vault: Keychain())
    }
    func start() {
        guard !started else { return }
        started = true
        #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("-TesteLimpo") {
                try? FileManager.default.removeItem(at: data)
                UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
                return
            }
        #endif
        switch UserDefaults.standard.string(forKey: "modo") {
        case "demo": demo()
        case "discord": connect(authorize: false)
        default: break
        }
    }
    private func begin(_ action: @escaping @MainActor () async throws -> Void) {
        cancel()
        let token = run
        busy = true
        error = nil
        job = Task {
            do { try await action() } catch {
                guard run == token else { return }
                self.error =
                    (error as? DiscordError)?.errorDescription
                    ?? "Não foi possível abrir os dados locais. Tente novamente."
            }
            if run == token { busy = false }
        }
    }
    func cancel() {
        run = UUID()
        job?.cancel()
        auth.cancel()
        busy = false
    }
    func demo() {
        demoFailure = true
        begin { [self] in
            if connectedFailure {
                try await api.logout()
                connectedFailure = false
            }
            let local = try await Studio.load(at: data)
            try Task.checkCancellation()
            studio = local
            UserDefaults.standard.set("demo", forKey: "modo")
        }
    }
    func connect(authorize: Bool = true) {
        demoFailure = false
        connectedFailure = true
        begin { [self] in
            guard api.config.valid else { throw DiscordError.configuration }
            if authorize {
                try await auth.connect(api, notice: false)
                try Task.checkCancellation()
                user = nil
                guilds = []
                bookmarks = []
                hook = nil
            }
            let who = try await api.profile()
            let list = try await api.guilds()
            let integration = try await api.hook()
            let file = localLinks(who.id)
            let links = try await Task.detached { try file.read() ?? [] }.value
            try Task.checkCancellation()
            user = who
            guilds = list
            bookmarks = links
            hook = integration
            UserDefaults.standard.set("discord", forKey: "modo")
        }
    }
    private func localLinks(_ id: String) -> LocalFile<[Bookmark]> {
        .init(url: root.appending(path: "salvos-\(id).json"))
    }
    func store(_ values: [Bookmark]) throws {
        guard let user else { throw DiscordError.expired }
        try localLinks(user.id).write(values)
        bookmarks = values
    }
    func leave() {
        cancel()
        studio?.flush()
        let connected = user != nil || connectedFailure
        studio = nil
        user = nil
        guilds = []
        hook = nil
        bookmarks = []
        error = nil
        UserDefaults.standard.removeObject(forKey: "modo")
        if connected { begin { [self] in try await api.logout() } }
    }
}

@main struct DobraApp: App {
    @State private var portal = Portal()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            Group {
                if let studio = portal.studio {
                    DemoHome(studio: studio).id(studio.epoch)
                } else if let user = portal.user {
                    ConnectedHome(user: user)
                } else {
                    Welcome()
                }
            }.environment(portal).modifier(Themed())
                .task { portal.start() }
                .onChange(of: phase) { if phase != .active { portal.studio?.flush() } }
        }
    }
}

struct Welcome: View {
    @Environment(\.theme) var t
    @Environment(Portal.self) var portal
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Mark().padding(.top, 40)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Dobra").font(.system(.largeTitle, design: .rounded, weight: .black))
                    Text("Retome cada conversa de onde parou.").font(.title2).foregroundStyle(
                        t.onSurfaceVariant)
                }.padding(.bottom, 24)
                if portal.busy {
                    ProgressView("Abrindo…")
                    Button("Cancelar") { portal.cancel() }.frame(minHeight: 44)
                } else {
                    if let error = portal.error {
                        ConnectionError(message: error) {
                            if portal.demoFailure { portal.demo() } else { portal.connect() }
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Button("Explorar demonstração", systemImage: "bubble.left.and.bubble.right") {
                            portal.demo()
                        }.buttonStyle(SolidButton())
                        Text("Converse, vote e responda em canais fictícios neste aparelho.").foregroundStyle(
                            t.onSurfaceVariant)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Button {
                            portal.connect()
                        } label: {
                            Label("Conectar Discord", systemImage: "arrow.up.right").font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 52).foregroundStyle(t.onPrimaryContainer)
                                .background(t.primaryContainer, in: RoundedRectangle(cornerRadius: 24))
                        }
                        Text("Veja seu perfil e seus servidores e organize links de mensagens.")
                            .foregroundStyle(t.onSurfaceVariant)
                    }
                }
                Text("Cliente independente, sem vínculo com o Discord.").font(.footnote).foregroundStyle(
                    t.onSurfaceVariant)
            }.padding(24)
        }.background(t.surface)
    }
}

struct ConnectionError: View {
    let message: String
    let retry: () -> Void
    @Environment(\.theme) var t
    var body: some View {
        VStack(alignment: .leading) {
            Label(message, systemImage: "exclamationmark.triangle").foregroundStyle(t.error)
            Button("Tentar novamente", action: retry).frame(minHeight: 44)
        }.padding(16).background(t.surfaceContainer, in: RoundedRectangle(cornerRadius: 16))
    }
}
