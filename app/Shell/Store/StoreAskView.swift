import OpenspotCore
import SwiftUI

struct StoreAskView: View {
    let model: SpotsModel
    let store: Store
    let ask: StoreAsk

    private var title: String {
        switch ask {
        case .install(let review): "Add \(review.name)?"
        case .clash(let review): "“\(review.name)” is already in My spots."
        case .update(let change): "Update \(change.name)?"
        case .revert(let change): "Replace your edited \(change.name)?"
        }
    }

    private var line: String {
        switch ask {
        case .install(let review): review.author.map { "By \($0) · Signed" } ?? "No one signed it, so add it only if you trust where it came from."
        case .clash: "Replace moves yours to the Trash. Keep Both installs this one under a new name. Its data stays either way."
        case .update(let change): change.powers.isEmpty ? "This version asks for nothing new." : (["This version asks for more than the one you have:"] + change.powers).joined(separator: "\n")
        case .revert(let change): (["Your copy goes to the Trash, and the version of its store takes its place. Its data stays."] + change.powers).joined(separator: "\n")
        }
    }

    private var warnings: [CanDoFact] {
        if case .install(let review) = ask { review.warnings } else { [] }
    }

    private var item: HubListItem? {
        let id = switch ask {
        case .install(let review), .clash(let review): review.id
        case .update(let change), .revert(let change): change.id
        }
        return (model.hub.store + model.hub.installed).first { $0.id == id }
    }

    var body: some View {
        Dialog(title: title, line: line) {
            if let item {
                HubItemIcon(model: model, kind: item.kind, side: SpotTokens.dialogTile)
                    .accessibilityHidden(true)
            } else {
                IconTile(symbol: "bag", color: SpotTheme.settings(.general), side: SpotTokens.dialogTile)
            }
        } content: {
            if !warnings.isEmpty {
                VStack(alignment: .leading, spacing: SpotTokens.pageRowGap) {
                    ForEach(warnings, id: \.words) { fact in
                        DialogRow { CanDoFactRow(fact: fact).tile } words: { CanDoFactRow(fact: fact).words }
                    }
                }
            }
        } buttons: {
            buttons
        }
    }

    @ViewBuilder
    private var buttons: some View {
        switch ask {
        case .install(let review):
            cancel("Cancel")
            Button("Review") { model.reviewAsked() }
                .buttonStyle(DialogButtonStyle(isMain: review.isRisky))
                .keyboardShortcut(review.isRisky ? .defaultAction : nil)
            Button("Add") { Task { await store.confirm() } }
                .buttonStyle(DialogButtonStyle(isMain: !review.isRisky))
                .keyboardShortcut(review.isRisky ? nil : .defaultAction)
        case .clash(let review):
            cancel("Stop")
            Button("Keep Both") { Task { await store.confirm(.keepBoth) } }
                .buttonStyle(DialogButtonStyle(isMain: review.isByAnother))
                .keyboardShortcut(review.isByAnother ? .defaultAction : nil)
            Button("Replace") { Task { await store.confirm(.replace) } }
                .buttonStyle(DialogButtonStyle(isMain: !review.isByAnother))
                .keyboardShortcut(review.isByAnother ? nil : .defaultAction)
        case .update:
            cancel("Cancel")
            Button("Update") { Task { await store.confirm() } }
                .buttonStyle(.dialogMain)
                .keyboardShortcut(.defaultAction)
        case .revert:
            cancel("Cancel")
            Button("Replace") { Task { await store.confirm(.replace) } }
                .buttonStyle(.dialogMain)
                .keyboardShortcut(.defaultAction)
        }
    }

    private func cancel(_ title: String) -> some View {
        Button(title) { store.dismissAsk() }
            .keyboardShortcut(.cancelAction)
    }
}
