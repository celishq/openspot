import Foundation
import os

extension SpotRun {
    var isLogged: Bool {
        !script.answersInApp && runs.records(spot)
    }

    static func silentFailure(of call: OpenCall, _ end: ScriptCall.End, errors: String) -> SpotError? {
        guard case .ended = end, case .ask(.show) = call.request.purpose, call.answered == nil else { return nil }
        return errors.split(whereSeparator: \.isNewline).last { !$0.allSatisfy(\.isWhitespace) }.map { SpotError.failed(0, String($0)) }
    }

    func failureText(of error: Error) -> String {
        let said = switch error as? SpotError {
        case .failed(_, let message, _) where !message.isEmpty: message
        case .timedOut: "\(spot.name) took too long, so Openspot stopped it."
        case .tooLarge: "\(spot.name) printed more than 32 MB in one frame, so Openspot stopped it."
        case let error?: "\(spot.name) failed. \(error.reason)"
        case nil: "\(spot.name) failed. \(error.localizedDescription)"
        }
        return fieldValues.hiding(said)
    }

    func fail(_ error: Error, tells: Bool = true, item: String? = nil) {
        let text = failureText(of: error)
        failure = text
        if failedItem != item { failedItem = item }
        runs.usage.failed(spot, fault: text, at: runs.clock.now())
        guard tells else { return Self.appLog.info("\(text, privacy: .public)") }
        onReport(.toast(.failure(text, fix: Failure(text, error: error).fix ?? (isLogged ? .failures(spot.id) : nil))))
    }
}
