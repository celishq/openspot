import Foundation

@MainActor
final class HostMode: OnceMode {
    override class var answersInApp: Bool {
        true
    }

    override func source(of call: Call, in run: SpotRun) -> Source? {
        let message = run.message(of: call.request, values: run.fieldValues)
        let (sheet, id, base, callID) = (run.spot.host, run.spot.id, runs.environment, call.id)
        let (stream, halt) = runs.answered { [weak runs] in
            guard let sheet else { return "" }
            let answer = try await sheet.answer([message.handler], input: message.text, base: base)
            for effect in answer.effects { await runs?.take(effect, of: id, call: callID) }
            return answer.frame
        }
        call.made.halt = { halt(nil) }
        call.onLimit = { halt(SpotError.timedOut) }
        return (stream, nil)
    }
}
