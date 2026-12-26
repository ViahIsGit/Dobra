import SwiftUI

#if DEBUG
    #Preview("Canal selecionado") {
        ChannelRow(room: Demo().rooms[0], active: true, draft: true) {}.padding()
    }
    #Preview("Novidades · escuro") {
        Marker(count: 3) {}.environment(\.theme, Theme(.dark)).padding().background(Theme(.dark).surface)
    }
    #Preview("Grupo · iPhone compacto") {
        let rows = Demo().seed("studio", now: .now)
        ScrollView {
            VStack(spacing: 0) {
                MessageRow(post: rows[1990], quote: nil) { _ in }
                MessageRow(post: rows[1991], quote: nil, grouped: true) { _ in }
                MessageRow(post: rows[1992], quote: rows[1990]) { _ in }
            }.frame(width: 320)
        }
    }
    #Preview("Compositor") {
        @Previewable @FocusState var focus: Bool
        let room = Demo().rooms[0]
        let file = LocalFile<Notebook>(url: URL.temporaryDirectory.appending(path: "preview.json"))
        let studio = Studio(file: file, book: Notebook(), posts: [:])
        Composer(studio: studio, room: room, focus: $focus)
    }
    #Preview("Reações · OLED") {
        ReactionPicker { _ in }.padding().background(.black).environment(\.theme, Theme(.oled))
    }
    #Preview("Falha · texto ampliado") {
        ScrollView { ConnectionError(message: "Sem conexão com o Discord. Verifique sua rede.") {} }
            .dynamicTypeSize(.accessibility2)
    }
    #Preview("Nome comprido · contraste") {
        ChannelRow(
            room: Room(
                id: "nome", server: "Oficina", category: "Fios",
                name: "créditos e agradecimentos da edição em vinil"), active: true
        ) {}
        .environment(\.theme, Theme(.dark, accent: .sage, high: true)).dynamicTypeSize(.accessibility1).frame(
            width: 300)
    }
#endif
