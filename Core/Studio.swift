import Foundation
import Observation

@MainActor @Observable
final class Studio {
    let service: Demo
    let file: LocalFile<Notebook>
    private(set) var book: Notebook
    private(set) var posts: [String: [Post]]
    var path: [String] {
        didSet {
            book.current = path.last
            if let id = path.last {
                book.recents.removeAll { $0 == id }
                book.recents.insert(id, at: 0)
                if !room(id).direct { book.server = room(id).server }
            }
            schedule()
        }
    }
    var error: String?
    var failedRooms = Set<String>()
    var highlight: String?
    var jump: Jump?
    var failNext = false
    var epoch = UUID()
    @ObservationIgnored var lastPoints: [String: ReadingPoint] = [:]
    @ObservationIgnored private var pending: Task<Void, Never>?
    struct Jump: Equatable {
        let token = UUID()
        let room: String
        var point: ReadingPoint?
    }

    init(service: Demo = Demo(), file: LocalFile<Notebook>, book: Notebook, posts: [String: [Post]]) {
        self.service = service
        self.file = file
        self.book = book
        self.posts = posts
        path = book.current.map { [$0] } ?? []
    }

    static func load(at url: URL) async throws -> Studio {
        let file = LocalFile<Notebook>(url: url)
        let service = Demo()
        let (book, posts) = try await Task.detached {
            let book = try file.read() ?? Notebook()
            return (book, service.history(book))
        }.value
        return Studio(service: service, file: file, book: book, posts: posts)
    }

    func room(_ id: String) -> Room { service.rooms.first { $0.id == id } ?? service.rooms[0] }
    func choose(_ server: String) {
        book.server = server
        schedule()
    }
    func open(_ id: String, post: String? = nil) {
        highlight = post
        if let post, let row = posts[id]?.firstIndex(where: { $0.id == post }) {
            let point = ReadingPoint(id: post, index: row, offset: 0)
            lastPoints[id] = point
            jump = Jump(room: id, point: point)
        } else {
            jump = nil
        }
        path = [id]
    }

    func initial(_ id: String) -> ReadingPoint? {
        lastPoints[id] ?? book.points[id]
            ?? (id == "studio" ? ReadingPoint(id: Demo.firstUnread, index: 1990, offset: 0) : nil)
    }

    func record(_ point: ReadingPoint, in id: String, epoch: UUID) {
        guard epoch == self.epoch, lastPoints[id] != point else { return }
        lastPoints[id] = point
        schedule()
    }

    func draft(_ id: String) -> Draft { book.drafts[id] ?? Draft() }
    func change(_ id: String, _ update: (inout Draft) -> Void) {
        failedRooms.remove(id)
        update(&book.drafts[id, default: Draft()])
        schedule()
    }
    func send(_ id: String) -> Bool {
        let draft = draft(id)
        guard draft.valid else { return false }
        let before = book
        do {
            if failNext {
                failNext = false
                throw LocalFailure.unavailable
            }
            let post = try book.send(draft, in: room(id))
            try persist()
            if posts[id]?.last?.id != post.id { posts[id, default: []].append(post) }
            failedRooms.remove(id)
            jump = Jump(room: id)
            return true
        } catch {
            book = before
            failedRooms.insert(id)
            return false
        }
    }

    func modify(_ post: Post, _ action: (inout Post) -> Void) {
        guard let i = posts[post.room]?.firstIndex(where: { $0.id == post.id }),
            var value = posts[post.room]?[i]
        else { return }
        action(&value)
        posts[post.room]?[i] = value
        book.changed[value.id] = value
        schedule()
    }
    func delete(_ post: Post) {
        guard post.own else { return }
        posts[post.room]?.removeAll { $0.id == post.id }
        book.removed.insert(post.id)
        book.changed[post.id] = nil
        book.saved.remove(post.id)
        if draft(post.room).quote == post.id { change(post.room) { $0.quote = nil } }
        schedule()
    }
    func save(_ post: Post) {
        if book.saved.remove(post.id) == nil { book.saved.insert(post.id) }
        schedule()
    }
    func simulate(_ id: String) {
        for (i, text) in ["Cheguei com a prova!", "O azul ficou incrível no papel.", "Quem vem ver?"]
            .enumerated()
        {
            let value = Post(
                id: UUID().uuidString, room: id, author: ["Lia Costa", "Caio Luz", "Lia Costa"][i], text: text,
                time: .now)
            book.changed[value.id] = value
            posts[id, default: []].append(value)
        }
        schedule()
    }
    func reset() {
        pending?.cancel()
        epoch = UUID()
        lastPoints = [:]
        book = Notebook()
        posts = service.history(book)
        highlight = nil
        jump = nil
        failNext = false
        error = nil
        failedRooms = []
        path = ["studio"]
        flush()
    }
    private func schedule() {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(280))
            if !Task.isCancelled { self?.flush() }
        }
    }
    private func persist() throws {
        book.points.merge(lastPoints) { _, new in new }
        try file.write(book)
    }
    func flush() {
        pending?.cancel()
        do {
            try persist()
            error = nil
        } catch { self.error = "Não foi possível gravar a demonstração neste aparelho." }
    }
}
