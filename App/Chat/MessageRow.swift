import SwiftUI
import UIKit

enum MessageAction {
    case thread(String)
    case reply(Post)
    case edit(Post)
    case delete(Post)
    case save(Post)
    case react(Post, String)
    case more(Post)
    case original(String)
    case media(Media)
}

struct MessageRow: View {
    let post: Post
    let quote: Post?
    var writable = true
    var grouped = false
    var saved = false
    var highlighted = false
    let action: (MessageAction) -> Void
    @Environment(\.theme) var t
    @Environment(\.dynamicTypeSize) var size
    @State private var revealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if post.id == Demo.firstUnread {
                HStack {
                    Rectangle().frame(height: 1)
                    Text("Primeiras não lidas").font(.caption.bold()).layoutPriority(1)
                    Fold().frame(width: 16, height: 16)
                }.foregroundStyle(t.primary).padding(.bottom, 8)
            }
            HStack(alignment: .top, spacing: 12) {
                if !size.isAccessibilitySize {
                    Avatar(name: post.author).opacity(grouped ? 0 : 1)
                }
                VStack(alignment: .leading, spacing: 4) {
                    if let quoteID = post.quote {
                        Button {
                            action(.original(quoteID))
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "arrowshape.turn.up.left")
                                Text(quote.map { "\($0.author)  \($0.text)" } ?? "Mensagem apagada")
                                    .font(.subheadline).lineLimit(2).multilineTextAlignment(.leading)
                            }.foregroundStyle(t.onSurfaceVariant).padding(.leading, 8)
                                .overlay(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 2).fill(t.primary).frame(width: 3)
                                }
                                .frame(minHeight: 44)
                        }.disabled(quote == nil).accessibilityHint("Abrir mensagem original")
                    }
                    if !grouped {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 8) {
                                author
                                time
                            }.fixedSize()
                            VStack(alignment: .leading) {
                                author
                                time
                            }
                        }
                    }
                    if !post.text.isEmpty { richText }
                    if post.covers {
                        HStack(spacing: 8) {
                            ForEach(0..<2) { i in
                                Button {
                                    action(.media(.art(i)))
                                } label: {
                                    Cover(index: i).clipShape(RoundedRectangle(cornerRadius: 12))
                                }.accessibilityHint("Ampliar capa")
                            }
                        }.padding(.vertical, 4)
                    }
                    if let code = post.code {
                        ScrollView(.horizontal) {
                            Text(code).font(.system(.subheadline, design: .monospaced)).padding(12)
                        }
                        .background(t.surfaceContainer, in: RoundedRectangle(cornerRadius: 8))
                    }
                    if let embed = post.embed, let url = URL(string: embed) {
                        Link(destination: url) {
                            VStack(alignment: .leading) {
                                Label("Material Design", systemImage: "arrow.up.right.square").bold()
                                Text("m3.material.io").font(.caption)
                            }.padding(12).frame(maxWidth: .infinity, alignment: .leading)
                                .background(t.surfaceContainer, in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                    if let photo = post.photo {
                        Button {
                            action(.media(.photo(photo)))
                        } label: {
                            Photo(file: photo).frame(maxWidth: .infinity).frame(height: 168).clipped()
                        }
                    }
                    if let thread = post.thread {
                        Button("Fio · créditos do vinil", systemImage: "bubble.left.and.bubble.right") {
                            action(.thread(thread))
                        }.font(.subheadline.bold()).foregroundStyle(t.primary).frame(minHeight: 44)
                    }
                    if post.edited { Text("Editada").font(.caption).foregroundStyle(t.onSurfaceVariant) }
                    if !post.reactions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 4) {
                                ForEach(post.reactions.keys.sorted(), id: \.self) { key in
                                    Reaction(
                                        symbol: key, count: post.reactions[key] ?? 0,
                                        active: post.mine.contains(key)
                                    ) { action(.react(post, key)) }
                                }
                                Button {
                                    action(.more(post))
                                } label: {
                                    Image(systemName: "face.smiling.inverse").frame(width: 44, height: 44)
                                }.accessibilityLabel("Mais reações")
                            }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.padding(.horizontal, 16).padding(.top, grouped ? 0 : t.compact ? 8 : 16).padding(.bottom, 4)
            .background(highlighted ? t.primaryContainer : t.surface)
            .contentShape(Rectangle()).buttonStyle(.plain)
            .contextMenu {
                if writable {
                    Button("Responder", systemImage: "arrowshape.turn.up.left") { action(.reply(post)) }
                }
                Button("Reagir", systemImage: "face.smiling") { action(.more(post)) }
                Button(saved ? "Remover dos salvos" : "Salvar", systemImage: "bookmark") { action(.save(post)) }
                Button("Copiar", systemImage: "doc.on.doc") { UIPasteboard.general.string = post.text }
                if post.own {
                    Button("Editar", systemImage: "pencil") { action(.edit(post)) }
                    Button("Apagar", systemImage: "trash", role: .destructive) { action(.delete(post)) }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityAction(named: "Ações da mensagem") { action(.more(post)) }
            .accessibilityActions { if writable { Button("Responder") { action(.reply(post)) } } }
    }
    var author: some View {
        HStack(spacing: 4) {
            Text(post.author).font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(post.own ? t.primary : t.secondary)
            if saved { Image(systemName: "bookmark.fill").accessibilityLabel("Salva") }
        }.onTapGesture { action(.more(post)) }
    }
    var time: some View {
        Text(post.time, format: .dateTime.hour().minute()).font(.caption).foregroundStyle(t.onSurfaceVariant)
    }
    @ViewBuilder var richText: some View {
        let parts = post.text.components(separatedBy: "||")
        ForEach(parts.indices, id: \.self) { i in
            if i % 2 == 1 && !revealed {
                Button("Revelar spoiler") { revealed = true }.font(.subheadline.bold()).frame(minHeight: 44)
                    .foregroundStyle(t.primary)
            } else if !parts[i].isEmpty {
                Text(styled(parts[i])).font(.body).fixedSize(horizontal: false, vertical: true)
                    .onTapGesture { action(.more(post)) }
                    .accessibilityLabel((grouped ? post.author + ". " : "") + parts[i])
            }
        }
    }
    func styled(_ raw: String) -> AttributedString {
        var value =
            (try? AttributedString(
                markdown: raw, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(raw)
        let plain = String(value.characters)
        for word in plain.split(whereSeparator: \.isWhitespace) {
            guard let range = value.range(of: String(word)) else { continue }
            if word.hasPrefix("@") {
                value[range].foregroundColor = t.primary
                value[range].font = .body.bold()
            }
            if word.hasPrefix("https://") { value[range].link = URL(string: String(word)) }
        }
        return value
    }
}

struct Reaction: View {
    let symbol: String
    let count: Int
    let active: Bool
    let tap: () -> Void
    @Environment(\.theme) var t
    var body: some View {
        Button {
            tap()
            t.tap()
        } label: {
            HStack(spacing: 4) {
                Text(symbol)
                if active { Image(systemName: "checkmark").font(.caption.bold()) }
                Text(count, format: .number).monospacedDigit().contentTransition(
                    t.reduce ? .identity : .numericText())
            }.font(.subheadline.bold()).padding(.horizontal, 10).padding(.vertical, 6)
                .foregroundStyle(active ? t.onPrimary : t.onSurface)
                .background(active ? t.primary : t.surfaceContainer, in: Capsule())
                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                .animation(t.motion, value: count)
        }.accessibilityLabel(
            symbol == "🅰️" ? "Votar na capa A" : symbol == "🅱️" ? "Votar na capa B" : "Reagir com \(symbol)"
        )
        .accessibilityValue("\(count) reações").accessibilityAddTraits(active ? .isSelected : [])
    }
}

struct ReactionPicker: View {
    let action: (String) -> Void
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))]) {
            ForEach(["❤️", "🎧", "👏", "🔥", "😍", "👍"], id: \.self) { item in
                Button(item) { action(item) }.font(.title2).frame(minWidth: 44, minHeight: 44).contentShape(
                    Rectangle())
            }
        }.buttonStyle(.plain)
    }
}
