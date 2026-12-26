import SwiftUI
import UIKit

// The top of the viewport, not the cell's center, is the coordinate origin.
struct Timeline: UIViewRepresentable {
    let room: String
    let writable: Bool
    let rows: [Post]
    let initial: ReadingPoint?
    let jump: Studio.Jump?
    let highlight: String?
    let saved: Set<String>
    let theme: Theme
    let size: DynamicTypeSize
    let action: (MessageAction) -> Void
    let record: (ReadingPoint) -> Void
    let report: (Int) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIView(context: Context) -> ReaderTable {
        let table = ReaderTable(frame: .zero, style: .plain)
        table.register(UITableViewCell.self, forCellReuseIdentifier: "post")
        table.backgroundColor = .clear
        table.separatorStyle = .none
        table.allowsSelection = false
        table.contentInsetAdjustmentBehavior = .never
        table.keyboardDismissMode = .interactive
        table.estimatedRowHeight = 92
        table.rowHeight = UITableView.automaticDimension
        table.delegate = context.coordinator
        table.dataSource = context.coordinator
        table.accessibilityIdentifier = "histórico"
        table.ready = { [weak c = context.coordinator] table in c?.layout(table) }
        return table
    }
    func updateUIView(_ table: ReaderTable, context: Context) { context.coordinator.update(self, table) }

    final class ReaderTable: UITableView {
        var ready: ((ReaderTable) -> Void)?
        override func layoutSubviews() {
            super.layoutSubviews()
            if bounds.width > 0 && bounds.height > 0 { ready?(self) }
        }
    }

    @MainActor final class Coordinator: NSObject, UITableViewDataSource, UITableViewDelegate {
        var model: Timeline
        var start = 0
        var active = false
        var moving = false
        var unread = 0
        var width: CGFloat = 0
        var last: ReadingPoint?
        var waiting = false

        init(_ model: Timeline) {
            self.model = model
            start = max(
                0,
                min(model.initial?.resolve(in: model.rows) ?? model.rows.count, model.rows.count)
                    - Demo.pageSize)
        }
        func layout(_ table: UITableView) {
            guard !moving else { return }
            if !active || width != table.bounds.width {
                width = table.bounds.width
                active = true
                move(table, to: last ?? model.initial)
            }
        }
        func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
            max(0, model.rows.count - start)
        }
        func tableView(_ tableView: UITableView, cellForRowAt path: IndexPath) -> UITableViewCell {
            let cell = tableView.dequeueReusableCell(withIdentifier: "post", for: path)
            cell.backgroundColor = .clear
            let index = start + path.row
            let row = model.rows[index]
            let quote = row.quote.flatMap { id in model.rows.first { $0.id == id } }
            let grouped = index > 0 && row.grouped(after: model.rows[index - 1])
            let content = MessageRow(
                post: row, quote: quote, writable: model.writable, grouped: grouped,
                saved: model.saved.contains(row.id),
                highlighted: model.highlight == row.id, action: model.action)
            let t = model.theme
            cell.contentConfiguration = UIHostingConfiguration {
                content.id(row.id).environment(\.theme, t).foregroundStyle(t.onSurface).tint(t.primary)
                    .environment(\.locale, Locale(identifier: "pt_BR"))
            }.margins(.all, 0)
            return cell
        }

        func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt path: IndexPath)
            -> UISwipeActionsConfiguration?
        {
            let post = model.rows[start + path.row]
            guard model.writable else { return nil }
            let reply = UIContextualAction(style: .normal, title: "Responder") { [weak self] _, _, done in
                self?.model.action(.reply(post))
                done(true)
            }
            reply.image = UIImage(systemName: "arrowshape.turn.up.left")
            reply.backgroundColor = UIColor(model.theme.primary)
            return UISwipeActionsConfiguration(actions: [reply])
        }

        func point(_ table: UITableView) -> ReadingPoint? {
            let top = table.contentOffset.y + table.adjustedContentInset.top
            guard
                let path = table.indexPathsForVisibleRows?.sorted().first(where: {
                    table.rectForRow(at: $0).maxY > top + 0.5
                })
            else { return nil }
            let index = start + path.row
            guard model.rows.indices.contains(index) else { return nil }
            return ReadingPoint(
                id: model.rows[index].id, index: index,
                offset: Double(max(0, top - table.rectForRow(at: path).minY)),
                next: index + 1 < model.rows.count ? model.rows[index + 1].id : nil,
                previous: index > 0 ? model.rows[index - 1].id : nil)
        }
        func move(_ table: UITableView, to target: ReadingPoint?, reload: Bool = false) {
            moving = true
            defer {
                moving = false
                capture(table)
            }
            let index = target?.resolve(in: model.rows) ?? (model.rows.count - 1)
            if index < start {
                start = max(0, index - Demo.pageSize)
                table.reloadData()
            } else if reload {
                table.reloadData()
            }
            guard index >= 0 else { return }
            let path = IndexPath(row: index - start, section: 0)
            UIView.performWithoutAnimation {
                table.layoutIfNeeded()
                table.scrollToRow(at: path, at: target == nil ? .bottom : .top, animated: false)
                table.layoutIfNeeded()
                let frame = table.rectForRow(at: path)
                let maxY = max(0, table.contentSize.height - table.bounds.height)
                let y: CGFloat
                if let target {
                    let offset = min(CGFloat(target.offset), max(0, frame.height - 1))
                    y = frame.minY + offset
                } else {
                    y = maxY
                }
                table.setContentOffset(CGPoint(x: 0, y: min(max(0, y), maxY)), animated: false)
                table.layoutIfNeeded()
            }
        }

        func update(_ new: Timeline, _ table: UITableView) {
            let old = model
            let incoming = new.rows.count - old.rows.count
            let changed =
                old.rows != new.rows || old.saved != new.saved || old.highlight != new.highlight
                || old.size != new.size || old.theme != new.theme
            let request = new.jump.flatMap { $0.room == new.room && $0 != old.jump ? $0 : nil }
            let anchor = active ? last : new.initial
            let bottom = table.contentSize.height - table.bounds.height - table.contentOffset.y < 12
            model = new
            start = min(start, max(0, new.rows.count - 1))
            guard active else {
                if changed { table.reloadData() }
                return
            }
            if let request {
                move(table, to: request.point, reload: changed)
            } else if changed && incoming == 0 && old.size == new.size && old.theme == new.theme
                && old.rows.indices.allSatisfy({ old.rows[$0].id == new.rows[$0].id })
            {
                let paths = (table.indexPathsForVisibleRows ?? []).filter { path in
                    let i = start + path.row
                    guard new.rows.indices.contains(i) else { return false }
                    let item = new.rows[i]
                    return old.rows[i] != item || old.saved.contains(item.id) != new.saved.contains(item.id)
                        || old.highlight == item.id || new.highlight == item.id || item.quote != nil
                }
                table.reconfigureRows(at: paths)
            } else if changed {
                if incoming > 0 && !bottom { count(unread + incoming) }
                move(table, to: incoming > 0 && bottom ? nil : anchor, reload: true)
            }
        }
        func count(_ value: Int) {
            guard value != unread else { return }
            unread = value
            let report = model.report
            Task { @MainActor in report(value) }
        }
        func capture(_ table: UITableView) {
            guard active, !moving, table.bounds.height > 0, let point = point(table) else { return }
            last = point
            model.record(point)
            if table.contentOffset.y + table.bounds.height >= table.contentSize.height - 5 { count(0) }
        }
        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            guard let table = scrollView as? UITableView, active, !moving else { return }
            capture(table)
            if table.contentOffset.y < 80 && start > 0 && !waiting && table.isDragging {
                waiting = true
                Task { @MainActor [weak self, weak table] in
                    guard let self, let table else { return }
                    defer { waiting = false }
                    guard let anchor = point(table), table.contentOffset.y < 100 else { return }
                    start = max(0, start - Demo.pageSize)
                    move(table, to: anchor, reload: true)
                }
            }
        }
        func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
            if let table = scrollView as? UITableView, table.contentOffset.y <= 1, start > 0,
                let anchor = point(table)
            {
                start = max(0, start - Demo.pageSize)
                move(table, to: anchor, reload: true)
            }
        }
    }
}
