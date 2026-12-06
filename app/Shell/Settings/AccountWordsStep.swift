import OpenspotCore
import SwiftUI

struct AccountWordsStep: AccountStep {
    let book: SettingsBook
    @Binding var step: SettingsAccountSheet.Step?
    @State private var words: [String] = []
    @State private var check: [Int] = []
    @State private var choices: [[String]] = []
    @State private var picks: [Int: String] = [:]
    @State private var failure: String?

    var body: some View {
        if check.isEmpty {
            shown
        } else {
            checking
        }
    }

    @ViewBuilder
    private var shown: some View {
        let isSaved = book.account?.backedUp == true
        title("Write them down", "In this order. Anyone with them is you, and nobody can reset them.")
        if let failure {
            RemarkLine(remark: Remark(failure, symbol: "exclamationmark.triangle", tone: .bad))
        }
        Grid(alignment: .leading, horizontalSpacing: SpotTokens.settingsWordsGapX, verticalSpacing: SpotTokens.settingsWordsGapY) {
            ForEach(0..<(words.count + 2) / 3, id: \.self) { line in
                GridRow {
                    ForEach(0..<3, id: \.self) { column in
                        let index = line * 3 + column
                        if index < words.count {
                            HStack(spacing: SpotTokens.settingsUseGap) {
                                Text("\(index + 1)").foregroundStyle(.secondary).monospacedDigit().frame(width: SpotTokens.settingsWordsNumber, alignment: .trailing)
                                Text(words[index]).font(.body.monospaced())
                            }
                        }
                    }
                }
            }
        }
        .padding(.vertical, SpotTokens.settingsTitleGap)
        .task { await reveal() }
        buttons(leading: {
            if !words.isEmpty {
                Button("Copy Words") { book.copy(words: words) }
                    .keyboardShortcut("c")
            }
        }, cancel: isSaved ? "Done" : "Later") {
            if !words.isEmpty, !isSaved {
                Button("I Wrote Them Down", action: wrote)
            }
        }
    }

    @ViewBuilder
    private var checking: some View {
        title("Pick each word you wrote", "Openspot checks two of them, so you know your words bring your key back.")
        if let failure {
            RemarkLine(remark: Remark(failure, symbol: "exclamationmark.triangle", tone: .bad))
        }
        ForEach(Array(zip(check, choices)), id: \.0) { place, offered in
            VStack(alignment: .leading, spacing: SpotTokens.settingsUseGap) {
                Text("Word \(place)").fontWeight(.semibold)
                HStack(spacing: SpotTokens.settingsGroupGap) {
                    ForEach(offered, id: \.self) { word in
                        Button(word) { pick(word, at: place) }
                            .buttonStyle(.bordered)
                            .tint(picks[place] == word ? .accentColor : nil)
                    }
                }
            }
        }
        buttons(leading: { Button("Show the Words Again") { check = [] } }, cancel: "Later") {
            EmptyView()
        }
    }

    private func reveal() async {
        guard words.isEmpty else { return }
        let shown = await book.words()
        words = shown.words
        failure = shown.failure
    }

    private func wrote() {
        words = []
        if book.account?.sync == true { return step = nil }
        let places = Array((1...12).shuffled().prefix(2)).sorted()
        choices = book.choices(at: places)
        picks = [:]
        failure = nil
        check = places
    }

    private func pick(_ word: String, at place: Int) {
        picks[place] = word
        failure = nil
        guard check.allSatisfy({ picks[$0] != nil }) else { return }
        let places = check, picked = check.compactMap { picks[$0] }
        Task {
            if let failure = await book.confirm(places, picked) {
                self.failure = failure
                picks = [:]
            } else {
                step = nil
                book.say("Your words are backed up")
            }
        }
    }
}
