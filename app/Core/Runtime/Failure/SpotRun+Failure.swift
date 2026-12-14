import Foundation
import os

extension SpotRun {
    var isLogged: Bool {
        !scriptMode.answersInApp && runs.records(spot)
    }

    static func silentFailure(of call: OpenCall, _ end: ScriptCall.End, errors: Data) -> SpotError? {
        guard case .ended = end, case .ask(.show) = call.request.purpose, call.answered == nil else { return nil }
        return String(decoding: errors, as: UTF8.self).split(whereSeparator: \.isNewline).last { !$0.allSatisfy(\.isWhitespace) }.map { SpotError.failed(0, String($0)) }
    }

    func fail(_ error: Error, tells: Bool = true, item: String? = nil) {
        let text = fieldValues.hiding(SpotError.line(of: error, by: spot.name))
        failure = text
        if failedItem != item { failedItem = item }
        runs.usage.failed(spot, fault: text, at: runs.clock.now())
        guard tells, !(runs.isPanelOpen && error as? SpotError == .timedOut) else { return Self.appLog.info("\(text, privacy: .public)") }
        onReport(.toast(.failure(text, fix: Failure(text, error: error).fix ?? (isLogged ? .failures(spot.id) : nil))))
    }
}
