import Foundation

struct CodeFind: Equatable, Sendable {
    let subject: String
    let line: String
    let sentence: String
    let symbol: String
    var coveredBy: SpotUse?
    var isQuiet = false
    var isUndeclared = false
    var row: SpotCanDo.Row = .also

    func isShown(with uses: Set<SpotUse>) -> Bool {
        if isUndeclared { return true }
        return !uses.contains(.fullAccess) && !isQuiet && !(coveredBy.map(uses.contains) ?? false)
    }
}
