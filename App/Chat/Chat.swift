import PhotosUI
import SwiftUI
import UIKit

struct Chat: View {
    let studio: Studio
    let room: Room
    @Environment(\.theme) var t
    @Environment(\.dynamicTypeSize) var size
    @State private var unread = 0
    @State private var back: ReadingPoint?
    @State private var recent = false
    @State private var selected: Post?
    @State private var afterSheet: MessageAction?
    @State private var editing: Post?
    @State private var removing: Post?
    @State private var media: Media?
    @FocusState private var focus: Bool
    var posts: [Post] { studio.posts[room.id] ?? [] }
    var writable: Bool { !room.locked && studio.service.features.contains(.localPost) }
    var body: some View {
        let id = room.id
        let epoch = studio.epoch
        VStack(spacing: 0) {
            Divider()
            Timeline(
                room: id, writable: writable, rows: posts, initial: studio.initial(id), jump: studio.jump,
                highlight: studio.highlight, saved: studio.book.saved, theme: t, size: size, action: act,
                record: { studio.record($0, in: id, epoch: epoch) }, report: { unread = $0 }
            )
            .overlay(alignment: .bottomTrailing) {
                if unread > 0 {
                    Marker(count: unread) {
                        back = studio.lastPoints[id]
                        studio.jump = .init(room: id)
                        unread = 0
                    }.padding(12)
                } else if let back {
                    Button {
                        studio.jump = .init(room: id, point: back)
                        self.back = nil
                    } label: {
                        Label("Voltar ao ponto", systemImage: "arrow.uturn.up")
                            .padding(.horizontal, 16).frame(minHeight: 44).background(
                                t.primaryContainer, in: Capsule())
                    }.foregroundStyle(t.onPrimaryContainer).padding(12)
                }
            }
            if studio.failedRooms.contains(id) || studio.error != nil {
                let failure = studio.failedRooms.contains(id)
                let error = failure ? "Falha no envio. Seu rascunho continua aqui." : studio.error ?? ""
                HStack {
                    Text(error).font(.footnote).foregroundStyle(t.error)
                    Button("Tentar de novo") {
                        if failure {
                            _ = studio.send(id)
                        } else {
                            studio.error = nil
                            studio.flush()
                        }
                    }.frame(minHeight: 44)
                }.padding(.horizontal, 16)
            }
            if writable {
                Composer(studio: studio, room: room, focus: $focus)
            } else {
                Label("Somente leitura", systemImage: "lock").font(.subheadline).padding(16)
            }
        }.background(t.surface)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(t.surface, for: .navigationBar).toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Button {
                        recent = true
                    } label: {
                        VStack(spacing: 0) {
                            HStack(spacing: 4) {
                                Text(room.title).font(.system(.headline, design: .rounded, weight: .bold))
                                Image(systemName: "chevron.down").font(.caption.bold())
                            }
                            Text(room.direct ? "Direta · Demonstração" : room.server + " · Demonstração").font(
                                .caption2
                            ).foregroundStyle(t.onSurfaceVariant)
                        }.lineLimit(1).frame(minHeight: 44)
                    }.foregroundStyle(t.onSurface).accessibilityIdentifier("trocar")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if let parent = room.parent {
                            Button("Voltar ao canal de origem", systemImage: "arrow.turn.up.left") {
                                studio.open(parent)
                            }
                        }
                        Button("Ler trecho anterior", systemImage: "arrow.up") {
                            let i = studio.initial(id)?.resolve(in: posts) ?? posts.count
                            let index = max(0, i - Demo.pageSize)
                            if posts.indices.contains(index) {
                                back = studio.lastPoints[id]
                                studio.jump = .init(
                                    room: id, point: ReadingPoint(id: posts[index].id, index: index, offset: 0))
                            }
                        }
                        Button("Simular 3 novas", systemImage: "text.bubble") {
                            back = nil
                            studio.simulate(id)
                        }
                        if writable {
                            Button("Falhar no próximo envio", systemImage: "exclamationmark.triangle") {
                                studio.failNext = true
                            }
                        }
                        Button("Ir ao fim", systemImage: "arrow.down") {
                            back = studio.lastPoints[id]
                            studio.jump = .init(room: id)
                        }
                    } label: {
                        Image(systemName: "ellipsis").frame(width: 44, height: 44)
                    }.accessibilityLabel("Opções do canal")
                }
            }
            .sheet(isPresented: $recent) { QuickSwitch(studio: studio) }
            .sheet(
                item: $selected,
                onDismiss: {
                    if let pending = afterSheet {
                        afterSheet = nil
                        act(pending)
                    }
                }
            ) { post in
                actions(for: post)
            }
            .sheet(item: $editing) { post in EditPost(post: post, studio: studio) }
            .confirmationDialog(
                "Apagar mensagem?",
                isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                titleVisibility: .visible, presenting: removing
            ) { post in
                Button("Apagar", role: .destructive) { studio.delete(post) }
                Button("Cancelar", role: .cancel) {}
            }
            .fullScreenCover(item: $media) { Gallery(media: $0) }
            .task(id: back) {
                if back != nil {
                    try? await Task.sleep(for: .seconds(16))
                    if !Task.isCancelled { back = nil }
                }
            }
            .task(id: studio.highlight) {
                guard studio.highlight != nil else { return }
                try? await Task.sleep(for: .seconds(3))
                if !Task.isCancelled { studio.highlight = nil }
            }
            .onDisappear { studio.flush() }
    }

    func actions(for post: Post) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(post.author).font(.headline)
                Text(post.text).lineLimit(2).foregroundStyle(t.onSurfaceVariant)
                if studio.service.features.contains(.reactions) { ReactionPicker { act(.react(post, $0)) } }
                Divider()
                if writable {
                    Button("Responder", systemImage: "arrowshape.turn.up.left") { act(.reply(post)) }
                }
                Button(
                    studio.book.saved.contains(post.id) ? "Remover dos salvos" : "Salvar",
                    systemImage: "bookmark"
                ) { act(.save(post)) }
                Button("Copiar", systemImage: "doc.on.doc") {
                    UIPasteboard.general.string = post.text
                    selected = nil
                }
                if post.own {
                    Button("Editar", systemImage: "pencil") { act(.edit(post)) }
                    Button("Apagar", systemImage: "trash", role: .destructive) { act(.delete(post)) }
                }
            }.buttonStyle(.bordered).controlSize(.large).padding(24)
        }.presentationDetents([.medium, .large]).presentationDragIndicator(.visible).presentationBackground(
            t.surface)
    }
    func act(_ action: MessageAction) {
        if selected != nil {
            afterSheet = action
            selected = nil
            return
        }
        switch action {
        case .thread(let id): studio.open(id)
        case .more(let post): selected = post
        case .save(let post):
            studio.save(post)
            t.tap()
        case .edit(let post): editing = post
        case .delete(let post): removing = post
        case .reply(let post):
            if writable {
                studio.change(room.id) { $0.quote = post.id }
                focus = true
            }
        case .react(let post, let emoji): studio.modify(post) { $0.react(emoji) }
        case .original(let id): studio.open(room.id, post: id)
        case .media(let item): media = item
        }
    }
}

struct EditPost: View {
    @State var post: Post
    let studio: Studio
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            Form { TextField("Mensagem", text: $post.text, axis: .vertical) }
                .navigationTitle("Editar mensagem")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancelar") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Salvar") {
                            studio.modify(post) {
                                $0.edited = true
                                $0.text = post.text
                            }
                            dismiss()
                        }.disabled(
                            post.photo == nil
                                && post.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
        }
    }
}

struct Marker: View {
    let count: Int
    let action: () -> Void
    @Environment(\.theme) var t
    var body: some View {
        Button(action: action) {
            Label(count == 1 ? "1 nova" : "\(count) novas", systemImage: "arrow.down")
                .font(.subheadline.bold()).padding(.leading, 16).padding(.trailing, 24)
                .padding(.vertical, 8).frame(minHeight: 44).foregroundStyle(t.onPrimary).background { Fold() }
        }.accessibilityHint("Ir ao fim e permitir voltar ao ponto anterior")
    }
}

struct Composer: View {
    let studio: Studio
    let room: Room
    var focus: FocusState<Bool>.Binding
    @Environment(\.theme) var t
    @State private var picker: PhotosPickerItem?
    @State private var loading = false
    @State private var photoError = false
    var body: some View {
        let id = room.id
        let draft = studio.draft(id)
        VStack(spacing: 4) {
            if let quote = draft.quote, let value = studio.posts[id]?.first(where: { $0.id == quote }) {
                HStack {
                    VStack(alignment: .leading) {
                        Text("Respondendo a \(value.author)").font(.caption.bold()).foregroundStyle(t.primary)
                        Text(value.text).lineLimit(1).font(.subheadline)
                    }
                    Spacer()
                    Button {
                        studio.change(id) { $0.quote = nil }
                    } label: {
                        Image(systemName: "xmark").frame(width: 44, height: 44)
                    }.accessibilityLabel("Cancelar resposta")
                }.padding(.leading, 12)
            }
            if loading { ProgressView("Carregando foto") }
            if photoError {
                Text("Não foi possível abrir a foto. Escolha outra.").font(.footnote).foregroundStyle(t.error)
            }
            if let file = draft.photo {
                HStack {
                    Photo(file: file).frame(height: 64)
                    Button("Remover foto") { studio.change(id) { $0.photo = nil } }.frame(minHeight: 44)
                }
            }
            HStack(alignment: .bottom, spacing: 4) {
                PhotosPicker(selection: $picker, matching: .images) {
                    Image(systemName: "photo").font(.title3).frame(width: 44, height: 44)
                }.accessibilityLabel("Anexar foto")
                TextField(
                    "Mensagem em \(room.title)",
                    text: Binding(
                        get: { studio.draft(id).text }, set: { value in studio.change(id) { $0.text = value } }),
                    axis: .vertical
                )
                .focused(focus).lineLimit(1...5).padding(.vertical, 11).accessibilityIdentifier("mensagem")
                Button {
                    if studio.send(id) { t.tap() }
                } label: {
                    Image(systemName: "arrow.up").font(.title3.bold()).frame(width: 44, height: 44)
                        .foregroundStyle(draft.valid ? t.onPrimary : t.onSurfaceVariant)
                        .background(draft.valid ? t.primary : t.surfaceContainer, in: Circle())
                }.disabled(!draft.valid || loading).accessibilityLabel("Enviar").accessibilityIdentifier(
                    "enviar")
            }
        }.padding(4).background(t.surfaceContainer, in: RoundedRectangle(cornerRadius: 26)).padding(
            .horizontal, 12
        ).padding(.vertical, 8)
            .task(id: picker) {
                guard let picker else { return }
                loading = true
                photoError = false
                defer {
                    if !Task.isCancelled {
                        loading = false
                        self.picker = nil
                    }
                }
                do {
                    guard let bytes = try await picker.loadTransferable(type: Data.self) else {
                        throw LocalFailure.invalid
                    }
                    try Task.checkCancellation()
                    let file = try await Task.detached { try Photos.store(bytes) }.value
                    try Task.checkCancellation()
                    studio.change(id) { $0.photo = file }
                } catch { if !Task.isCancelled { photoError = true } }
            }
    }
}
