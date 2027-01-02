import OpenspotCore
import SwiftUI

struct SpotItemsView: View {
    @Environment(\.spotSurfaceEdge) private var surface
    private let host: any ItemsHost
    private let list: ItemList
    private let room: CGFloat
    private let look: ListLook
    @State private var drag = SpotListDrag()

    init(host: any ItemsHost, room: CGFloat = SpotTokens.listRoom, width: CGFloat? = nil) {
        self.host = host
        self.room = room
        let list = host.list
        self.list = list
        look = host.tableScroll == nil ? .plain : width.map(list.look) ?? .plain
    }

    private static var bottomFade: CGFloat { 2 * SpotTokens.padding }

    private var isMovable: Bool {
        look.takesDrags && list.isMovable
    }

    private var selected: () -> Int {
        { [host] in host.selectedRow() }
    }

    private var selectedRun: () -> String? {
        { [list, selected] in list.run(at: selected()) }
    }

    private var isGrid: Bool {
        list.perLine > 1
    }

    var body: some View {
        if list.shown.isEmpty {
            Text(emptyText)
                .font(SpotType.body)
                .modifier(SpotSecondaryText())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.identity)
        } else if let table = look.table {
            VStack(spacing: SpotTokens.partGap) {
                ListTitles(table: table, scroll: host.tableScroll, sort: list.columns?.sort, asked: list.sorting.pending) { [host] in host.sort(by: $0) }
                    .padding(.leading, list.picked == nil ? 0 : SpotTokens.rowCheck + SpotTokens.wordsGap)
                pinnedRows(around: pinnedScroll.modifier(ItemsFade(bottom: Self.bottomFade)))
            }
            .onChange(of: table.overflow, initial: true) { [host] _, overflow in host.tableScroll?.take(overflow: overflow) }
        } else if isGrid || (list.topRows.isEmpty && list.bottomRows.isEmpty) {
            scroll
        } else {
            pinnedRows(around: pinnedScroll)
        }
    }

    private func pinnedRows(around scroll: some View) -> some View {
        VStack(spacing: SpotTokens.listRowGap) {
            pinned(list.topRows)
            if !list.scrollingRows.isEmpty {
                scroll
            } else {
                Spacer(minLength: 0)
            }
            if list.setsApart {
                Rectangle()
                    .fill(SpotTheme.ink.opacity(SpotTheme.fill))
                    .frame(height: 1)
                    .frame(height: SpotTokens.pinRuleRoom)
            }
            pinned(list.bottomRows)
        }
    }

    @ViewBuilder
    private func pinned(_ rows: RowGroup) -> some View {
        if !rows.isEmpty { group(rows) }
    }

    private var emptyText: String {
        if list.isSearching { return "Searching" }
        if list.isLoading { return list.loadingWords ?? "Loading…" }
        if list.hasFailed { return "Could not load" }
        if list.search == .script && list.query.isEmpty { return "Type to search" }
        return list.query.isEmpty ? "Nothing here yet" : "No results"
    }

    private var scroll: some View {
        Group {
            if isGrid { grid } else { lineScroll }
        }
        .modifier(ItemsFade(bottom: Self.bottomFade))
        .padding(.vertical, -SpotTokens.padding)
    }

    private var arrowScroll: SpotArrowScroll {
        SpotArrowScroll(nudge: { [list] in list.nudge }, searches: 0, row: look.step, onEdges: { [host] in host.scrolled(toTop: $0, toEnd: $1) }, scroll: drag.scroll)
    }

    private var bottomInset: CGFloat {
        list.lines.fits(in: room) ? SpotTokens.padding : Self.bottomFade
    }

    private var pinnedScroll: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) { group(list.scrollingRows) }
                .modifier(ItemsFollow(selection: selected, items: list.shown, proxy: proxy))
                .modifier(arrowScroll)
                .onChange(of: list.landedSearches) {
                    guard let run = list.scrollingRows.items.first?.run else { return }
                    DispatchQueue.main.async { proxy.scrollTo(run, anchor: .top) }
                }
        }
    }

    private var lineScroll: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) { group(list.scrollingRows) }
                .safeAreaPadding(.top, SpotTokens.padding)
                .safeAreaPadding(.bottom, bottomInset)
                .modifier(ItemsFollow(selection: selected, items: list.shown, proxy: proxy))
                .modifier(arrowScroll)
                .onChange(of: list.landedSearches) {
                    guard let run = list.shown.first?.run else { return }
                    DispatchQueue.main.async { proxy.scrollTo(run, anchor: .top) }
                }
        }
    }

    private var grid: some View {
        SpotItemGrid(list: list, host: host, selection: selected, bottomInset: bottomInset, bottomFade: Self.bottomFade)
    }

    private func group(_ group: RowGroup) -> some View {
        Group {
            if group.place == .scrolling {
                LazyVStack(spacing: look.gap) { rows(of: group) }
            } else {
                VStack(spacing: look.gap) { rows(of: group) }
            }
        }
        .modifier(SpotPointerMove(over: { [host, drag, look] place, moved in
            guard drag.row.held == nil else { return }
            host.point(at: place.flatMap { group.item(at: $0.y, in: look) }, moved: moved)
        }))
        .overlay(alignment: .top) {
            if group.place == .scrolling {
                SpotHeldRow(drag: drag.row) { run in
                    if let item = group.items.first(where: { $0.run == run }) { rowLabel(item, in: group) }
                }
            }
        }
        .simultaneousGesture(DragGesture(minimumDistance: SpotTokens.menuDragStart, coordinateSpace: .scrollView).onChanged { [list, drag] pull in
            drag.follow(pull) { y in
                group.item(at: y).flatMap { $0.file == nil ? list.drag(of: $0.run) : nil }
            }
        }.onEnded { [host, drag] _ in
            drag.land { host.move($0) }
        }, isEnabled: group.place == .scrolling && isMovable)
    }

    private func rows(of group: RowGroup) -> some View {
        let nearEnd = group.place == .scrolling ? group.items.dropLast(SpotTokens.firstScreen(perLine: 1)).last?.run ?? group.items.first?.run : nil
        return ForEach(group.items, id: \.run) { item in
            VStack(spacing: look.gap) {
                if let section = group.sections[item.run] {
                    Text(section)
                        .font(SpotType.detail.weight(.semibold))
                        .modifier(SpotSecondaryText())
                        .padding(.horizontal, SpotTokens.padding)
                        .frame(maxWidth: .infinity, minHeight: SpotTokens.listSection, maxHeight: SpotTokens.listSection, alignment: .bottomLeading)
                        .modifier(SpotRowShift(drag: drag.row, line: .head(item.run)))
                }
                Group {
                    if item.isSelectable {
                        Button {
                            if drag.row.held == nil { host.run(item) }
                        } label: {
                            rowLabel(item, in: group)
                        }
                        .buttonStyle(.plain)
                    } else {
                        rowLabel(item, in: group)
                    }
                }
                .modifier(SpotFileDragSource(items: [item], hasFiles: item.file != nil, onDrop: { [host] in host.dragOut($0) }))
                .modifier(SpotRowShift(drag: drag.row, line: .row(item.run)))
                .accessibilityActions {
                    if isMovable, group.place == .scrolling {
                        Button("Move Up") { step(item, by: -1) }
                        Button("Move Down") { step(item, by: 1) }
                    }
                }
                .onAppear { [host] in if item.run == nearEnd { host.nearsEnd() } }
            }
        }
    }

    private func step(_ item: SpotItem, by step: Int) {
        if let move = list.drag(of: item.run)?.stepped(by: step)?.move { host.move(move) }
    }

    @ViewBuilder
    private func rowLabel(_ item: SpotItem, in group: RowGroup) -> some View {
        if item.isHeading {
            ListHeading(item: item, isSelected: { [selectedRun, run = item.run] in selectedRun() == run })
        } else {
            tile(item, in: group)
        }
    }

    private func tile(_ item: SpotItem, in group: RowGroup) -> some View {
        let edges = look.edges(of: item, in: group, full: surface.inner())
        let row = SpotRoundShape(top: edges.top, bottom: edges.bottom)
        let height = look.row(of: item)
        let isTall = height > look.step - look.gap
        return HStack(alignment: isTall ? .top : .center, spacing: SpotTokens.wordsGap) {
            if list.takes(item) { RowCheck(isOn: list.picked?.holds(item.run) == true).frame(height: SpotTokens.tableLine) }
            if let table = look.table, table.holds(item) { ListCells(table: table, item: item, scroll: host.tableScroll, failure: failureMark(of: item)) } else { words(of: item) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, SpotTokens.padding)
        .frame(height: height)
        .background(SpotTheme.ink.opacity(item.isSelectable ? SpotTheme.fill : 0), in: row)
        .modifier(SpotLiveSelectionRing(isSelected: { [selectedRun, run = item.run] in selectedRun() == run }, shape: row, marksMenu: true))
        .contentShape(row)
        .modifier(SpotShake(count: { [host, run = item.run] in host.refusals(of: run) }))
    }

    private func failureMark(of item: SpotItem) -> ItemFailureMark {
        ItemFailureMark(failure: { [host, run = item.run] in host.failure(of: run) }, tips: host.tips, id: item.run)
    }

    private func words(of item: SpotItem) -> some View {
        let recording = host.recordingRow
        return HStack(spacing: SpotTokens.wordsGap) {
            RowLead(item: item)
            Spacer(minLength: 0)
            if let amount = list.columns?.amount?.text(of: item), !amount.isEmpty { ListAmount(text: amount) }
            if let key = list.number(of: item.run) {
                RowHotkey(key: key, number: item.number, color: item.dot)
            } else if let number = item.number {
                SpotRowNumber(number: number, color: item.dot)
            }
            if let shortcut = item.shortcut {
                LiveKeyLabel(text: shortcut, recording: recording?.run == item.run ? recording : nil)
            }
            failureMark(of: item)
            if isMovable, !item.isPinned, !item.isNewRow, item.file == nil {
                SpotRowHandle(drag: drag.row, run: item.run, isSelected: { [selectedRun, run = item.run] in selectedRun() == run })
            }
            if item.isToggle {
                ItemSwitch(isOn: item.isOn)
            } else if item.isOn {
                Image(systemName: "checkmark")
                    .font(SpotType.body.weight(.semibold))
                    .foregroundStyle(SpotTheme.ink)
            }
        }
    }
}

private struct RowLead: View {
    let item: SpotItem
    @Environment(\.spotViewPlace) private var place
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        let wait = place.model?.waitLine.words(of: item.run)
        HStack(spacing: SpotTokens.wordsGap) {
            if wait != nil {
                Image(systemName: "progress.indicator")
                    .symbolEffect(.variableColor.iterative, isActive: isShown)
                    .font(SpotType.body)
                    .foregroundStyle(SpotTheme.ink)
                    .frame(width: SpotTokens.listIconSize, height: SpotTokens.listIconSize)
            } else {
                SpotItemPicture(item: item, size: SpotTokens.listIconSize)
                    .overlay(alignment: .bottomTrailing) { SpotToneDot(color: item.dot, side: SpotTokens.listIconSize) }
            }
            VStack(alignment: .leading, spacing: SpotType.lineGap) {
                Text(item.title)
                    .font(SpotType.body)
                    .foregroundStyle(SpotTheme.ink)
                    .lineLimit(1)
                if let subtitle = wait ?? item.subtitle {
                    Text(subtitle)
                        .font(SpotType.detail)
                        .modifier(SpotSecondaryText())
                        .lineLimit(1)
                }
            }
        }
    }
}

private struct RowHotkey: View {
    let key: Int
    let number: NumberReading?
    let color: PartColor?
    @Environment(\.spotViewPlace) private var place

    var body: some View {
        if place.showsHotkeys {
            SpotKeyLabel(text: "cmd+\(key)", isRecording: false)
        } else if let number {
            SpotRowNumber(number: number, color: color)
        }
    }
}

private struct LiveKeyLabel: View {
    let text: String
    let recording: RowRecording?

    var body: some View {
        if let recording {
            SpotKeyLabel(text: text, isRecording: true, recordingWords: recording.words, held: recording.keys.held)
        } else {
            SpotKeyLabel(text: text, isRecording: false)
        }
    }
}

private struct ItemSwitch: View {
    let isOn: Bool

    var body: some View {
        Toggle("", isOn: .constant(isOn))
            .toggleStyle(.switch)
            .labelsHidden()
            .controlSize(.small)
            .tint(SpotTheme.accent)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityValue(isOn ? "On" : "Off")
    }
}

private struct ItemsFade: ViewModifier {
    let bottom: CGFloat
    @State private var edges = SpotScrollEdges()

    func body(content: Content) -> some View {
        content
            .modifier(SpotScrollEdgeTracker(edges: $edges))
            .mask {
                VStack(spacing: 0) {
                    LinearGradient(colors: [SpotTheme.mask.opacity(1 - edges.top), SpotTheme.mask], startPoint: .top, endPoint: .bottom)
                        .frame(height: SpotTokens.padding)
                    SpotTheme.mask
                    LinearGradient(colors: [SpotTheme.mask, SpotTheme.mask.opacity(1 - edges.bottom)], startPoint: .top, endPoint: .bottom)
                        .frame(height: bottom)
                }
            }
    }
}

private struct ItemsFollow: ViewModifier {
    let selection: () -> Int
    let items: [SpotItem]
    let proxy: ScrollViewProxy
    var motion: Animation?

    func body(content: Content) -> some View {
        content.onChange(of: selection()) { _, index in
            guard items.indices.contains(index) else { return }
            withAnimation(motion) { proxy.scrollTo(items[index].run) }
        }
    }
}
