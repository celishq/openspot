import OpenspotCore
import SwiftUI

struct StoreAskView: View {
    let model: SpotsModel
    let store: Store
    let ask: StoreAsk

    static func title(_ ask: StoreAsk) -> String {
        switch ask {
        case .install(let review): "Add \(review.name)?"
        case .clash(let review): "“\(review.name)” is already in My spots."
        case .update(let change): "Update \(change.name)?"
        case .revert(let change): "Replace your edited \(change.name)?"
        }
    }

    static func message(_ ask: StoreAsk) -> String {
        switch ask {
        case .install(let review): ([review.author.map { "By \($0) · Signed" }].compactMap { $0 } + [""] + review.warnings.map { "⚠︎ \($0)" }).joined(separator: "\n").trimmingCharacters(in: .newlines)
        case .clash: "Replace moves yours to the Trash. Keep Both installs this one under a new name. Its data stays either way."
        case .update(let change): change.powers.isEmpty ? "This version asks for nothing new." : (["This version asks for more than the one you have:"] + change.powers).joined(separator: "\n")
        case .revert(let change): (["Your copy goes to the Trash, and the version of its store takes its place. Its data stays."] + change.powers).joined(separator: "\n")
        }
    }

    var body: some View {
        switch ask {
        case .install(let review):
            Button("Add") { Task { await store.confirm() } }
                .keyboardShortcut(review.isRisky ? nil : .defaultAction)
            Button("Review") { model.reviewAsked() }
                .keyboardShortcut(review.isRisky ? .defaultAction : nil)
            Button("Cancel", role: .cancel) {}
        case .clash:
            Button("Replace") { Task { await store.confirm(.replace) } }
                .keyboardShortcut(.defaultAction)
            Button("Keep Both") { Task { await store.confirm(.keepBoth) } }
            Button("Stop", role: .cancel) {}
        case .update:
            Button("Update") { Task { await store.confirm() } }
                .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        case .revert:
            Button("Replace") { Task { await store.confirm(.replace) } }
                .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        }
    }
}
