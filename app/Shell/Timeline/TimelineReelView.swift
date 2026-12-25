import OpenspotCore
import SwiftUI

struct TimelineReelView: View {
    let reel: TimelineReel
    let model: SpotsModel?
    @State private var isShown = false

    var body: some View {
        NavigationSplitView {
            TimelineList(reel: reel)
                .navigationSplitViewColumnWidth(min: SpotTokens.timelineList.lowerBound, ideal: SpotTokens.timelineList.lowerBound, max: SpotTokens.timelineList.upperBound)
                .frame(minWidth: SpotTokens.timelineList.lowerBound)
                .searchable(text: Binding(get: { reel.query }, set: { reel.search($0) }), placement: .sidebar, prompt: "Search")
                .toolbar {
                    ToolbarItem {
                        Menu {
                            Picker("Spot", selection: Binding(get: { reel.spot }, set: { reel.show(spot: $0) })) {
                                Text("All Spots").tag(String?.none)
                                ForEach(reel.spots, id: \.self) { id in Text(reel.looks[id]?.name ?? id).tag(String?.some(id)) }
                            }
                            .pickerStyle(.inline)
                        } label: {
                            Label("Filter", systemImage: reel.spot == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                        }
                        .help("Show only one spot")
                    }
                }
        } detail: {
            ZStack {
                TimelineStage(reel: reel, value: shownValue, isShown: isShown, act: act)
                if reel.isLocked { TimelineLock { Task { await reel.unlock() } } }
            }
            .ignoresSafeArea(edges: .top)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(reel.isLocked ? "Unlock" : "Lock", systemImage: reel.isLocked ? "lock.fill" : "lock.open") {
                        if reel.isLocked { Task { await reel.unlock() } } else { reel.lock() }
                    }
                    .help(reel.isLocked ? "Unlock the Timeline" : "Lock the Timeline")
                }
            }
        }
        .sheet(isPresented: Binding(get: { reel.explains }, set: { if !$0 { Task { await reel.endExplaining() } } })) {
            TimelineIntro { Task { await reel.endExplaining() } }
        }
        .onChange(of: reel.selected?.id) { isShown = false }
        .onKeyPress(keys: [.upArrow, .downArrow]) { press in
            let steps = press.key == .upArrow ? -1 : 1
            if press.modifiers.contains(.shift) { reel.extend(by: steps) } else { reel.step(by: steps) }
            return .handled
        }
        .onKeyPress(phases: .down) { press in
            switch (press.key, press.modifiers) {
            case (.return, []): act(.copy)
            case (KeyEquivalent("c"), .command): act(.copy)
            default: return .ignored
            }
            return .handled
        }
    }

    private var shownValue: String? {
        guard let record = reel.selected else { return nil }
        return record.kind == .secret && isShown ? reel.value(of: record)?.text : record.text
    }

    private func act(_ act: TimelineAct) {
        guard reel.selected != nil else { return }
        switch act {
        case .copy:
            do {
                let count = try reel.copy(to: SpotClipboard())
                guard count > 0 else { return }
                model?.toast(ToastNote(words: count == 1 ? "Copied" : "Copied \(count) entries"), of: SpotsModel.timelineSpot)
            } catch {
                model?.toast(ToastNote(words: (error as? SpotError)?.reason ?? error.localizedDescription, kind: .failure), of: SpotsModel.timelineSpot)
            }
        case .show: isShown.toggle()
        }
    }
}
