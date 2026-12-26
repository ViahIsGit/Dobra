import Foundation

struct Demo: ConversationService {
    let features: Set<Feature> = [.servers, .saved, .direct, .localPost, .history, .reactions]
    let servers = ["Oficina", "Clube da Rua", "Grão"]
    let rooms = [
        Room(id: "studio", server: "Oficina", category: "Criação", name: "estúdio"),
        Room(id: "mix", server: "Oficina", category: "Criação", name: "mixagem"),
        Room(id: "board", server: "Oficina", category: "Equipe", name: "avisos", locked: true),
        Room(id: "thread", server: "Oficina", category: "Fios", name: "créditos do vinil", parent: "studio"),
        Room(id: "street", server: "Clube da Rua", category: "Passeios", name: "rolês"),
        Room(id: "food", server: "Clube da Rua", category: "Passeios", name: "onde-comer"),
        Room(id: "beans", server: "Grão", category: "Café", name: "receitas"),
        Room(id: "bag", server: "Grão", category: "Café", name: "torradores"),
        Room(id: "lia", server: "", category: "Diretas", name: "Lia Costa"),
        Room(id: "caio", server: "", category: "Diretas", name: "Caio Luz"),
    ]
    static let firstUnread = "studio-1990"
    static let pageSize = 40

    func history(_ book: Notebook) -> [String: [Post]] {
        let extras = Dictionary(grouping: book.changed.values, by: \.room)
        var result = [String: [Post]]()
        for room in rooms {
            var rows = seed(room.id, now: book.start).filter {
                !book.removed.contains($0.id) && book.changed[$0.id] == nil
            }
            rows += extras[room.id] ?? []
            result[room.id] = rows.sorted { $0.time == $1.time ? $0.id < $1.id : $0.time < $1.time }
        }
        return result
    }

    func seed(_ id: String, now: Date) -> [Post] {
        let lines: [String: [String]] = [
            "mix": [
                "Ouviram a faixa 3 de fone?", "A voz ficou bem mais perto. Como salvou a sessão?",
                "Usa esse padrão aqui.", "Fechou! @Você consegue mandar o baixo separado?",
            ],
            "board": ["A entrega do disco é na sexta, até as 18h.", "A votação da capa está em **#estúdio**."],
            "thread": [
                "Quem tocou a cuíca no lado B?", "Foi o Beto! Na ficha vai Roberto Dias.",
                "Obrigada, vou fechar o encarte.",
            ],
            "street": ["Bora fotografar a feira no sábado?", "Topo. Encontro às 8h no coreto?"],
            "food": ["O pão de queijo da esquina voltou!", "Me espera, tô descendo."],
            "beans": ["18 g de café, 270 ml de água.", "Moagem média?", "Isso! Terminei em 2min40."],
            "bag": ["Chegou o lote da Mantiqueira.", "Tem cheiro de goiabada, sério."],
            "lia": ["Já viu as duas capas?", "Quero muito saber qual você colocaria na estante."],
            "caio": ["Passo aí com o teste de impressão às cinco, beleza?"],
        ]
        let ending = [
            "E se o nome ficar bem pequeno no canto?",
            "Fiz duas capas pra **Maré Alta**. Qual vai pro vinil?",
            "Vota aqui embaixo. A é sol, B é onda.",
            "A **B** tem o ritmo do refrão. Já consigo ver a agulha descendo.",
            "Eu iria de *A*. O sol me lembra a primeira faixa.",
            "@Você qual delas guardaria na estante?",
            "Tem uma pista no verso: ||a onda vira uma montanha||",
            "Subi as referências de cor.",
            "Dá pra testar em papel sem brilho?",
            "Já pedi uma prova na gráfica. Chega às cinco.",
            "Vamos decidir a capa antes de fechar os créditos?",
        ]
        let names = ["Lia Costa", "Caio Luz", "Bia Rocha", "Tom Reis"]
        let topics = [
            "a bateria", "a faixa de abertura", "a gravação ao vivo", "a voz da Lia", "a percussão", "a ponte",
            "a introdução",
        ]
        let notes = [
            "ficou linda assim.", "podia entrar mais cedo?", "me lembrou o show no cais.",
            "sumiu na última versão!", "ainda está bem alta.", "ganhou espaço agora.",
        ]
        let count = id == "studio" ? 2000 : lines[id, default: []].count
        return (0..<count).map { i in
            let end = i - 1989
            let author: String
            let text: String
            if id != "studio" {
                author = id == "lia" ? names[0] : id == "caio" ? names[1] : names[i % 4]
                text = lines[id]![i]
            } else if end >= 0 {
                author = names[[1, 0, 0, 1, 2, 3, 0, 0, 1, 2, 3][end]]
                text = ending[end]
            } else {
                author = names[(i / 2) % 4]
                text = "Escuta o take \(i / 12 + 1), \(topics[i % 7]) \(notes[(i / 7) % 6])"
            }
            var post = Post(
                id: "\(id)-\(i)", room: id, author: author, text: text,
                time: now.addingTimeInterval(Double(i - count) * 68))
            if id == "studio" && end == 1 {
                post.covers = true
                post.reactions = ["🅰️": 4, "🅱️": 7]
            }
            if id == "studio" && end == 3 {
                post.quote = Self.firstUnread
                post.reactions = ["❤️": 3]
            }
            if id == "studio" && end == 10 { post.thread = "thread" }
            if id == "studio" && end == 7 { post.embed = "https://m3.material.io/" }
            if id == "mix" && i == 2 {
                post.code = "export --faixa 03 --arquivo mare-alta-baixo-isolado.wav --taxa 48000"
            }
            return post
        }
    }

    func search(_ term: String, in posts: [String: [Post]]) -> [Post] {
        let clean = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return [] }
        return rooms.flatMap { room in
            (posts[room.id] ?? []).reversed().filter {
                "\($0.author) \($0.text) \(room.title) \(room.server)".localizedStandardContains(clean)
            }
        }
    }
}
