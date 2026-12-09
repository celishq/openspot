import Foundation

extension PlaygroundCommand {
    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .open(let words) = self else { return nil }
        guard let app = context.app else { return CommandAnswer.notRunning(["playground open", words].compactMap { $0 }.joined(separator: " ")) }
        return CommandAnswer.work {
            let place = words.flatMap(PlaygroundPlace.init(place:))
            guard words == nil || place != nil, await app.playground(at: place) else {
                throw SpotError.failed(1, "`\(words ?? "")` is no page of the Playground. Give a page such as block/text or example/<name>, or no page.")
            }
            return ""
        }
    }
}
