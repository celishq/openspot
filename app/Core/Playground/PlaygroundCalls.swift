import Foundation

struct PlaygroundCalls {
    let app: (any RunningApp)?

    func open(_ words: String?) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning(["playground open", words].compactMap { $0 }.joined(separator: " ")) }
        return CommandAnswer.work {
            let place = words.flatMap(PlaygroundPlace.init(place:))
            guard words == nil || place != nil, await app.playground(at: place) else {
                throw SpotError.failed(1, "`\(words ?? "")` is no page of the Playground. Give a page such as block/text or example/<name>, or no page.")
            }
            return ""
        }
    }
}
