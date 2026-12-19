import OpenspotCore
import SwiftUI

struct TimelineList: View {
    let reel: TimelineReel

    var body: some View {
        ScrollViewReader { proxy in
            list.onChange(of: reel.focus) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
    }

    private var list: some View {
        List(selection: Binding(get: { Set(reel.chosen.map(\.id)) }, set: { reel.select($0) })) {
            ForEach(reel.sections) { section in
                Section(section.title) {
                    ForEach(section.records) { record in
                        TimelineRecordRow(record: record, look: reel.looks[record.spot])
                            .tag(record.id)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .contextMenu(forSelectionType: String.self) { ids in
            Button("Delete", systemImage: "trash", role: .destructive) { delete(ids) }
                .disabled(ids.isEmpty)
        }
        .onDeleteCommand { delete(Set(reel.chosen.map(\.id))) }
    }

    @Environment(\.undoManager) private var undo

    private func delete(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        reel.delete(ids)
        undo?.registerUndo(withTarget: reel) { reel in MainActor.assumeIsolated { reel.restore(ids) } }
        undo?.setActionName(ids.count == 1 ? "Delete Copy" : "Delete \(ids.count) Copies")
    }
}
