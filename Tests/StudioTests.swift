import Foundation
import Testing

@testable import Dobra

@Suite("Leitura e demonstração")
struct StudioTests {
    let service = Demo()
    @Test func history() throws {
        let book = Notebook()
        let timeline = service.history(book)
        let posts = try #require(timeline["studio"])
        #expect(posts.count == 2000)
        #expect((posts + posts).unique().count == 2000)
        let point = ReadingPoint(
            id: posts[800].id, index: 800, offset: 14.5, next: posts[801].id, previous: posts[799].id)
        let partial = Array(posts.suffix(1240))
        #expect(point.resolve(in: partial) == 40)
        #expect(point.resolve(in: posts) == 800)
        #expect(point.resolve(in: []) == nil)
        var deleted = posts
        deleted.remove(at: 800)
        #expect(deleted[try #require(point.resolve(in: deleted))].id == point.next)
        deleted.remove(at: 800)
        #expect(deleted[try #require(point.resolve(in: deleted))].id == point.previous)
        #expect(service.search("mare alta", in: timeline).first?.id == Demo.firstUnread)
        #expect(service.search("#mixagem", in: timeline).count == 4)
        #expect(!service.search("Lia Costa", in: timeline).isEmpty)
    }
    @Test @MainActor func roundTrip() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("demo")
        let studio = try await Studio.load(at: url)
        #expect(studio.path == ["studio"])
        #expect(studio.initial("studio")?.id == Demo.firstUnread)
        studio.change("studio") {
            $0.text = "Minha escolha"
            $0.quote = Demo.firstUnread
        }
        studio.failNext = true
        #expect(!studio.send("studio"))
        #expect(studio.draft("studio").text == "Minha escolha")
        studio.open("mix")
        #expect(!studio.failedRooms.contains("mix"))
        studio.open("studio")
        #expect(studio.failedRooms.contains("studio"))
        #expect(studio.send("studio"))
        #expect(!studio.send("studio"))
        #expect(studio.posts["studio"]?.count == 2001)
        let sent = try #require(studio.posts["studio"]?.last)
        #expect(sent.quote == Demo.firstUnread)
        studio.save(sent)
        studio.change("studio") { $0.text = "Rascunho A" }
        let point = ReadingPoint(id: "studio-138", index: 138, offset: 27.5)
        studio.record(point, in: "studio", epoch: studio.epoch)
        studio.simulate("studio")
        studio.open("mix")
        #expect(!studio.draft("mix").valid)
        studio.change("mix") { $0.text = "Rascunho B" }
        studio.open("studio")
        #expect(studio.initial("studio") == point)
        studio.flush()
        let restored = try await Studio.load(at: url)
        #expect(restored.path == ["studio"])
        #expect(restored.initial("studio") == point)
        #expect(restored.book.saved.contains(sent.id))
        #expect(restored.draft("studio").text == "Rascunho A")
        #expect(restored.draft("mix").text == "Rascunho B")
        #expect(restored.posts["studio"]?.count == 2004)
        restored.modify(sent) { $0.text = "Editada" }
        #expect(restored.book.changed[sent.id]?.text == "Editada")
        restored.delete(sent)
        #expect(!restored.book.saved.contains(sent.id))
        restored.reset()
        #expect(restored.book.drafts.isEmpty)
        #expect(restored.posts["studio"]?.count == 2000)
    }
    @Test func votesAndDuplicates() throws {
        var book = Notebook()
        let draft = Draft(text: "Oi")
        var item = try book.send(draft, in: service.rooms[0])
        let second = try book.send(draft, in: service.rooms[0])
        #expect(item == second)
        #expect(book.changed.count == 1)
        item.react("A")
        #expect(item.reactions["A"] == 1)
        item.react("A")
        #expect(item.reactions.isEmpty)
        #expect(throws: LocalFailure.self) { try book.send(Draft(text: "teste"), in: service.rooms[2]) }
    }
    @Test func contrast() {
        func luminance(_ rgb: Int) -> Double {
            func channel(_ n: Int) -> Double {
                let c = Double(n & 255) / 255
                return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(rgb >> 16) + 0.7152 * channel(rgb >> 8) + 0.0722 * channel(rgb)
        }
        func ratio(_ a: Int, _ b: Int) -> Double {
            let x = luminance(a)
            let y = luminance(b)
            return (max(x, y) + 0.05) / (min(x, y) + 0.05)
        }
        for mode in Mode.allCases {
            for accent in Accent.allCases {
                let i = Ink(mode, accent)
                #expect(ratio(i.p, i.onP) >= 4.5)
                #expect(ratio(i.container, i.onContainer) >= 4.5)
                for background in [i.bg, i.layer] {
                    for text in [i.text, i.muted, i.p, i.second, i.third, i.danger] {
                        #expect(ratio(text, background) >= 4.5)
                    }
                    #expect(ratio(i.line, background) >= 3)
                }
            }
        }
    }
}
