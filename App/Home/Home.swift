import SwiftUI

struct DemoHome: View {
    @Bindable var studio: Studio
    @Environment(\.horizontalSizeClass) var horizontal
    @Environment(\.theme) var t
    @State private var destination = "Servidores"
    @State private var search = ""
    @State private var hidden = false
    @State private var collapsed: Set<String> = []
    @State private var profile = false
    @State private var results: [Post] = []
    @Namespace private var fold
    var body: some View {
        Group {
            if horizontal == .regular {
                NavigationSplitView {
                    root.navigationSplitViewColumnWidth(min: 320, ideal: 372, max: 480)
                } detail: {
                    NavigationStack {
                        if let id = studio.path.last {
                            chat(id)
                        } else {
                            ContentUnavailableView(
                                "Selecione uma conversa", systemImage: "bubble.left.and.bubble.right")
                        }
                    }
                }
            } else {
                NavigationStack {
                    root.navigationDestination(
                        isPresented: Binding(
                            get: { !studio.path.isEmpty }, set: { if !$0 { studio.path = [] } })
                    ) {
                        if let id = studio.path.last { chat(id) }
                    }
                }
            }
        }.sheet(isPresented: $profile) { Profile(studio: studio) }
    }
    func chat(_ id: String) -> some View {
        Chat(studio: studio, room: studio.room(id)).id(id)
    }
    var root: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                if destination == "Servidores" {
                    Button {
                        hidden.toggle()
                    } label: {
                        Image(systemName: "sidebar.left").frame(width: 44, height: 44)
                    }.accessibilityLabel(hidden ? "Mostrar servidores" : "Recolher servidores")
                }
                Text("Demonstração").font(.system(.headline, design: .rounded, weight: .bold))
                Spacer()
                Button {
                    profile = true
                } label: {
                    Avatar(name: "Você").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Perfil").accessibilityIdentifier("perfil")
            }.padding(.horizontal, 16)
            SearchBar(text: $search, hint: "Buscar mensagens, autores e canais").padding(.horizontal, 16)
            if !search.isEmpty || destination == "Salvos" {
                resultList
            } else if destination == "Diretas" {
                ScrollView {
                    VStack { ForEach(studio.service.rooms.filter(\.direct)) { room in channel(room) } }.padding(
                        .horizontal, 16)
                }
            } else {
                HStack(alignment: .top, spacing: 0) {
                    if !hidden { rail }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(studio.book.server).font(.system(.title2, design: .rounded, weight: .bold))
                                .padding(.bottom, 8)
                            let rooms = studio.service.rooms.filter { $0.server == studio.book.server }
                            ForEach(
                                rooms.map(\.category).reduce(into: [String]()) {
                                    if !$0.contains($1) { $0.append($1) }
                                }, id: \.self
                            ) { category in
                                Button {
                                    if collapsed.remove(category) == nil { collapsed.insert(category) }
                                } label: {
                                    HStack {
                                        Image(
                                            systemName: collapsed.contains(category)
                                                ? "chevron.right" : "chevron.down")
                                        Text(category.uppercased()).tracking(1)
                                        Spacer()
                                    }.font(.caption.bold()).foregroundStyle(t.onSurfaceVariant).frame(
                                        minHeight: 44
                                    ).contentShape(Rectangle())
                                }.accessibilityValue(collapsed.contains(category) ? "Recolhida" : "Expandida")
                                if !collapsed.contains(category) {
                                    ForEach(rooms.filter { $0.category == category }) { room in channel(room) }
                                }
                            }
                        }.padding(.horizontal, 16)
                    }
                }
            }
            Connected(
                options: [
                    ("Servidores", "square.stack.3d.up"), ("Diretas", "bubble.left.and.bubble.right"),
                    ("Salvos", "bookmark"),
                ].filter { item in
                    studio.service.features.contains(
                        item.0 == "Servidores" ? .servers : item.0 == "Diretas" ? .direct : .saved)
                }, selection: $destination
            ).padding(.horizontal, 16).padding(.bottom, 8)
        }.background(t.surface).navigationTitle("Dobra").toolbar(.hidden, for: .navigationBar)
            .onChange(of: destination) { search = "" }
    }
    var rail: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(studio.service.servers, id: \.self) { server in
                    let selected = studio.book.server == server
                    Button {
                        withAnimation(t.reduce ? nil : .spring(duration: 0.3, bounce: 0.08)) {
                            studio.choose(server)
                        }
                    } label: {
                        Image(
                            systemName: server == "Oficina"
                                ? "waveform" : server == "Grão" ? "cup.and.saucer.fill" : "camera.fill"
                        )
                        .font(.title3.bold()).frame(width: 52, height: 52)
                        .foregroundStyle(selected ? t.onPrimary : t.onSurfaceVariant)
                        .background {
                            if selected {
                                Fold().matchedGeometryEffect(id: "servidor", in: fold)
                            } else {
                                Circle().fill(t.surface)
                            }
                        }.contentShape(Rectangle())
                    }.accessibilityLabel(server).accessibilityAddTraits(selected ? .isSelected : [])
                }
            }.padding(.vertical, 12)
        }.frame(width: 76).background(t.surfaceContainer, in: RoundedRectangle(cornerRadius: 24)).padding(
            .leading, 8)
    }
    func channel(_ room: Room) -> some View {
        ChannelRow(
            room: room, active: studio.book.recents.first == room.id,
            draft: studio.book.drafts[room.id]?.valid == true
        ) { studio.open(room.id) }
    }
    var resultList: some View {
        let saved = destination == "Salvos"
        let values =
            search.isEmpty
            ? studio.posts.values.flatMap { $0 }.filter { studio.book.saved.contains($0.id) }.sorted {
                $0.time > $1.time
            } : results.filter { !saved || studio.book.saved.contains($0.id) }
        return ScrollView {
            LazyVStack(alignment: .leading) {
                if values.isEmpty {
                    ContentUnavailableView(
                        saved ? "Nenhuma mensagem salva" : "Nada encontrado",
                        systemImage: saved ? "bookmark" : "magnifyingglass")
                }
                ForEach(values) { post in
                    Button {
                        studio.open(post.room, post: post.id)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(studio.room(post.room).title) · \(post.author)").font(.subheadline.bold())
                                .foregroundStyle(t.primary)
                            Text(post.text.isEmpty ? "Foto" : post.text).lineLimit(3)
                        }.frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
                            .padding(.vertical, 8).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    Divider()
                }
            }.padding(.horizontal, 16)
        }.task(id: search + (studio.path.last ?? "")) {
            let term = search
            let service = studio.service
            let snapshot = studio.posts
            results = []
            try? await Task.sleep(for: .milliseconds(140))
            guard !term.isEmpty, !Task.isCancelled else { return }
            let found = await Task.detached { service.search(term, in: snapshot) }.value
            if !Task.isCancelled { results = found }
        }
    }
}

struct SearchBar: View {
    @Binding var text: String
    let hint: String
    @Environment(\.theme) var t
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").accessibilityHidden(true)
            TextField(hint, text: $text).submitLabel(.search).accessibilityIdentifier("busca")
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Limpar busca")
            }
        }.padding(.leading, 16).padding(.trailing, 8).frame(minHeight: 48).background(
            t.surfaceContainer, in: Capsule())
    }
}

struct ChannelRow: View {
    let room: Room
    var active = false
    var draft = false
    let tap: () -> Void
    @Environment(\.theme) var t
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 8) {
                if room.direct {
                    Avatar(name: room.name)
                } else {
                    Image(systemName: room.icon).frame(minWidth: 20)
                }
                Text(room.name).multilineTextAlignment(.leading).fontWeight(active ? .bold : .regular)
                Spacer(minLength: 0)
                if draft { Image(systemName: "pencil").accessibilityLabel("Rascunho") }
                if active { Fold().frame(width: 16, height: 20) }
            }.padding(.horizontal, 12).padding(.vertical, 8).frame(minHeight: 48).contentShape(Rectangle())
                .foregroundStyle(active ? t.onPrimaryContainer : t.onSurface)
                .background(
                    active ? t.primaryContainer : t.surface, in: RoundedRectangle(cornerRadius: active ? 20 : 8)
                )
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : []).accessibilityIdentifier(
            "canal-" + room.id)
    }
}

struct QuickSwitch: View {
    let studio: Studio
    @State private var query = ""
    @Environment(\.dismiss) var dismiss
    @Environment(\.theme) var t
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    SearchBar(text: $query, hint: "Buscar conversa")
                    let recent = studio.book.recents.map { studio.room($0) }
                    let all = (recent + studio.service.rooms).unique()
                    ForEach(["Rascunhos", "Recentes", "Outras conversas"], id: \.self) { group in
                        let items = all.filter { room in
                            let draft = studio.book.drafts[room.id]?.valid == true
                            let section =
                                draft ? "Rascunhos" : recent.contains(room) ? "Recentes" : "Outras conversas"
                            return group == section
                                && (query.isEmpty
                                    || (room.server + room.title).localizedStandardContains(query))
                        }
                        if !items.isEmpty {
                            Text(group).font(.caption.bold()).foregroundStyle(t.onSurfaceVariant).padding(
                                .top, 8)
                            ForEach(items) { room in
                                ChannelRow(
                                    room: room, active: room.id == studio.path.last, draft: group == "Rascunhos"
                                ) {
                                    dismiss()
                                    if studio.path.last != room.id { studio.open(room.id) }
                                }
                            }
                        }
                    }
                }.padding(16)
            }.background(t.surface).navigationTitle("Trocar de conversa").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Fechar") { dismiss() } }
        }.presentationDetents([.medium, .large])
    }
}
