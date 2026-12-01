import Foundation

struct PlaygroundCalls {
    let app: (any RunningApp)?

    func open(_ place: String?) -> CommandAPI.Work {
        guard let app else { return CommandAnswer.notRunning(["playground open", place].compactMap { $0 }.joined(separator: " ")) }
        return CommandAnswer.work {
            guard await app.playground(at: place) else {
                throw SpotError.failed(1, "`\(place ?? "")` is no page of the Playground. Give a page such as block/text or example/<name>, or no page.")
            }
            return ""
        }
    }
}
