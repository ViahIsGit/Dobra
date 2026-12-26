import SwiftUI

struct ConnectedHome: View {
    let user: Identity
    @Environment(Portal.self) var portal
    @Environment(\.theme) var t
    @State private var query = ""
    @State private var destination = "Servidores"
    @State private var adding = false
    @State private var profile = false
    @State private var notice = false
    @State private var problem: String?
    func server(_ id: String) -> String {
        id == "@me" ? "Diretas" : portal.guilds.first { $0.id == id }?.name ?? "Servidor " + id
    }
    var groups: [String: [Bookmark]] {
        Dictionary(
            grouping: portal.bookmarks.filter {
                query.isEmpty || "\($0.title) \($0.note) \(server($0.server))".localizedStandardContains(query)
            }, by: \.server)
    }
    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                SearchBar(
                    text: $query,
                    hint: destination == "Salvos" ? "Buscar título, nota ou servidor" : "Buscar servidor"
                ).padding(.horizontal, 16)
                if let problem { Text(problem).foregroundStyle(t.error) }
                if let error = portal.error {
                    ConnectionError(message: error) { portal.connect(authorize: true) }
                }
                if portal.busy { ProgressView("Atualizando…") }
                if destination == "Servidores" {
                    List {
                        ForEach(
                            portal.guilds.filter { query.isEmpty || $0.name.localizedStandardContains(query) }
                        ) { guild in
                            if let url = URL(string: "https://discord.com/channels/" + guild.id) {
                                Link(destination: url) {
                                    HStack {
                                        Avatar(name: guild.name)
                                        Text(guild.name).foregroundStyle(t.onSurface)
                                        Spacer()
                                        Image(systemName: "arrow.up.right")
                                    }.frame(minHeight: 44)
                                }.accessibilityHint("Abrir servidor no Discord")
                            }
                        }
                    }.listStyle(.plain).refreshable { portal.connect(authorize: false) }
                        .overlay {
                            if portal.guilds.isEmpty {
                                ContentUnavailableView("Nenhum servidor", systemImage: "square.stack.3d.up")
                            }
                        }
                } else {
                    List {
                        ForEach(groups.keys.sorted(), id: \.self) { key in
                            Section(server(key)) {
                                ForEach(groups[key] ?? []) { item in
                                    if let link = Bookmark(item.address, title: item.title, note: item.note),
                                        let url = URL(string: link.address)
                                    {
                                        Link(destination: url) {
                                            VStack(alignment: .leading, spacing: 4) {
                                                Label(item.title, systemImage: "arrow.up.right")
                                                if !item.note.isEmpty {
                                                    Text(item.note).foregroundStyle(t.onSurfaceVariant)
                                                }
                                            }.frame(minHeight: 44)
                                        }.swipeActions {
                                            Button("Remover", role: .destructive) { remove(item) }
                                        }.contextMenu { Button("Remover", role: .destructive) { remove(item) } }
                                    }
                                }
                            }
                        }
                    }.listStyle(.plain).overlay {
                        if groups.isEmpty {
                            ContentUnavailableView(
                                "Nenhum link", systemImage: "bookmark",
                                description: Text("Salve uma mensagem pelo link copiado no Discord."))
                        }
                    }
                    Button("Salvar link", systemImage: "plus") { adding = true }.buttonStyle(SolidButton())
                        .padding(.horizontal, 16)
                }
                Connected(
                    options: [("Servidores", "square.stack.3d.up"), ("Salvos", "bookmark")].filter {
                        portal.api.features.contains($0.0 == "Salvos" ? .saved : .servers)
                    }, selection: $destination
                ).padding(.horizontal, 16).padding(.bottom, 8)
            }.background(t.surface).navigationTitle("Conectado").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            profile = true
                        } label: {
                            Avatar(name: user.title).frame(width: 44, height: 44)
                        }.accessibilityLabel("Perfil")
                    }
                    if portal.api.features.contains(.notice) {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button {
                                notice = true
                            } label: {
                                Image(systemName: "megaphone").frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("Publicar aviso").disabled(portal.busy)
                        }
                    }
                }
        }.onChange(of: destination) { query = "" }
            .sheet(isPresented: $adding) { AddBookmark() }
            .sheet(isPresented: $profile) { Profile(studio: nil) }
            .sheet(isPresented: $notice) { Publish() }
    }
    func remove(_ item: Bookmark) {
        do {
            try portal.store(portal.bookmarks.filter { $0.id != item.id })
            problem = nil
        } catch { problem = "Não foi possível remover o link." }
    }
}

struct AddBookmark: View {
    @Environment(Portal.self) var portal
    @Environment(\.dismiss) var dismiss
    @Environment(\.theme) var t
    @State private var address = ""
    @State private var title = ""
    @State private var note = ""
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Link da mensagem", text: $address, axis: .vertical).textInputAutocapitalization(
                        .never
                    ).autocorrectionDisabled().keyboardType(.URL)
                    TextField("Título", text: $title)
                    TextField("Nota", text: $note, axis: .vertical)
                } footer: {
                    Text(
                        "Cole um link de https://discord.com/channels/… O título e a nota ficam neste aparelho. O Dobra não lê a mensagem."
                    )
                }
                if let error { Text(error).foregroundStyle(t.error) }
                Button("Salvar") {
                    guard let item = Bookmark(address, title: title, note: note) else {
                        error = "Confira o domínio e os três identificadores do link de mensagem."
                        return
                    }
                    do {
                        try portal.store([item] + portal.bookmarks.filter { $0.address != address })
                        dismiss()
                    } catch { self.error = "Não foi possível salvar. Tente novamente." }
                }
            }.navigationTitle("Salvar link").toolbar { Button("Cancelar") { dismiss() } }
        }
    }
}

struct Publish: View {
    @Environment(Portal.self) var portal
    @Environment(\.dismiss) var dismiss
    @Environment(\.theme) var t
    @State private var text = ""
    @State private var status = ""
    @State private var busy = false
    @State private var confirm = false
    @State private var success = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Integração") {
                    Text(
                        "O aviso será publicado por um webhook, com identidade própria. Escolha o servidor e o canal no Discord."
                    )
                    if let hook = portal.hook {
                        Text(hook.name ?? "Webhook \(hook.id)").bold()
                        if let guild = portal.guilds.first(where: { $0.id == hook.guild_id }) {
                            Text(guild.name)
                        }
                        Text("Canal autorizado · \(hook.channel_id)")
                    }
                    Button(portal.hook == nil ? "Autorizar canal" : "Trocar canal") {
                        busy = true
                        status = ""
                        Task {
                            defer { busy = false }
                            do {
                                try await portal.auth.connect(portal.api, notice: true)
                                portal.hook = try await portal.api.hook()
                            } catch { failed(error) }
                        }
                    }
                }
                if let hook = portal.hook {
                    Section("Conteúdo") {
                        TextField("Escreva o aviso", text: $text, axis: .vertical).lineLimit(3...10)
                        Text("\(text.utf16.count) de 2.000").font(.caption)
                    }
                    Section("Prévia · \(hook.name ?? "Integração")") {
                        Text(verbatim: text)
                        Button("Revisar e publicar") { confirm = true }
                            .disabled(
                                text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    || text.utf16.count > 2000)
                    }.confirmationDialog(
                        "Publicar pela integração no canal \(hook.channel_id)?", isPresented: $confirm,
                        titleVisibility: .visible
                    ) {
                        Button("Publicar agora") {
                            busy = true
                            status = ""
                            Task {
                                defer { busy = false }
                                do {
                                    try await portal.api.publish(text, expected: hook.id)
                                    success = true
                                    status = "Publicação confirmada pelo Discord."
                                    text = ""
                                    t.tap()
                                } catch { failed(error) }
                            }
                        }
                        Button("Cancelar", role: .cancel) {}
                    } message: {
                        Text(verbatim: text)
                    }
                }
                if busy { ProgressView("Aguardando o Discord…") }
                if !status.isEmpty { Text(status).foregroundStyle(success ? t.secondary : t.error) }
            }.navigationTitle("Publicar aviso").toolbar { Button("Fechar") { dismiss() } }
                .disabled(busy)
        }.interactiveDismissDisabled(busy)
    }
    func failed(_ error: Error) {
        success = false
        status = (error as? DiscordError)?.errorDescription ?? "Operação interrompida."
    }
}
