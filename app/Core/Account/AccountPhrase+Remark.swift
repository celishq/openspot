import Foundation

extension AccountPhrase {
    public func remark(isSignedIn: Bool) -> Remark? {
        let finished = typed.dropLast(text.last?.isWhitespace == true ? 0 : 1)
        if let problem { return Remark(problem, symbol: "exclamationmark.triangle", tone: .bad) }
        if let account {
            return isSignedIn
                ? Remark("Replaces the account on this Mac", symbol: "exclamationmark.triangle", tone: .warn, detail: AccountKey.short(account))
                : Remark("Signs in as", symbol: "checkmark.circle", tone: .good, detail: AccountKey.short(account))
        }
        if let unknown = finished.first(where: { !$0.isKnown }) { return Remark("\(unknown.text) isn't a recovery word", symbol: "exclamationmark.triangle", tone: .bad) }
        if let completion { return Remark("Did you mean \(completion)?", symbol: "questionmark.circle") }
        return text.isEmpty ? nil : Remark(counter)
    }
}
