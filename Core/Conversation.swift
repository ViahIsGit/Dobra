import Foundation

enum Feature: Hashable, Sendable {
    case servers, direct, saved, history, localPost, reactions, notice
}

protocol ConversationService: Sendable {
    var features: Set<Feature> { get }
}

struct Room: Identifiable, Hashable, Sendable {
    let id: String
    let server: String
    let category: String
    let name: String
    var locked = false
    var parent: String?
    var direct: Bool { server.isEmpty }
    var icon: String {
        direct ? "person" : locked ? "lock" : parent != nil ? "bubble.left.and.text.bubble.right" : "number"
    }
    var title: String { direct ? name : "#" + name }
}

struct Post: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let room: String
    let author: String
    var text: String
    let time: Date
    var quote: String?
    var covers = false
    var thread: String?
    var code: String?
    var embed: String?
    var photo: String?
    var reactions: [String: Int] = [:]
    var mine: Set<String> = []
    var edited = false
    var own: Bool { author == "Você" }

    mutating func react(_ emoji: String) {
        if mine.remove(emoji) != nil {
            if reactions[emoji, default: 0] <= 1 {
                reactions[emoji] = nil
            } else {
                reactions[emoji, default: 0] -= 1
            }
        } else {
            mine.insert(emoji)
            reactions[emoji, default: 0] += 1
        }
    }

    func grouped(after previous: Post?) -> Bool {
        guard let previous else { return false }
        return quote == nil && previous.author == author && time.timeIntervalSince(previous.time) < 300
    }
}

struct Draft: Codable, Equatable, Sendable {
    var id = UUID().uuidString
    var text = ""
    var photo: String?
    var quote: String?
    var valid: Bool { photo != nil || !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

struct ReadingPoint: Codable, Equatable, Sendable {
    let id: String
    let index: Int
    let offset: Double
    var next: String?
    var previous: String?

    func resolve(in posts: [Post]) -> Int? {
        guard !posts.isEmpty else { return nil }
        for candidate in [id, next, previous].compactMap({ $0 }) {
            if let found = posts.firstIndex(where: { $0.id == candidate }) { return found }
        }
        return min(max(0, index), posts.count - 1)
    }
}

struct Notebook: Codable, Sendable {
    var drafts: [String: Draft] = [:]
    var points: [String: ReadingPoint] = [:]
    var saved: Set<String> = []
    var changed: [String: Post] = [:]
    var removed: Set<String> = []
    var recents = ["studio"]
    var current: String? = "studio"
    var server = "Oficina"
    var start = Date.now

    mutating func send(_ draft: Draft, in room: Room, at time: Date = .now) throws -> Post {
        guard !room.locked, draft.valid else { throw LocalFailure.invalid }
        if let existing = changed[draft.id] { return existing }
        let post = Post(
            id: draft.id, room: room.id, author: "Você", text: draft.text,
            time: time, quote: draft.quote, photo: draft.photo)
        changed[post.id] = post
        if drafts[room.id]?.id == draft.id { drafts[room.id] = nil }
        return post
    }
}

enum LocalFailure: Error { case invalid, unavailable }

struct LocalFile<Value: Codable & Sendable>: Sendable {
    let url: URL
    func read() throws -> Value? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try JSONDecoder().decode(Value.self, from: Data(contentsOf: url))
    }
    func write(_ value: Value) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let bytes = try JSONEncoder().encode(value)
        #if os(iOS)
            try bytes.write(to: url, options: [.atomic, .completeFileProtection])
        #else
            try bytes.write(to: url, options: .atomic)
        #endif
    }
}

extension Array where Element: Identifiable {
    func unique() -> Self {
        var seen = Set<Element.ID>()
        return filter { seen.insert($0.id).inserted }
    }
}
