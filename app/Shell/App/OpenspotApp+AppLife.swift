import AppKit
import OpenspotCore

extension OpenspotApp {
    private static let answerPause: TimeInterval = 0.2

    func quit() {
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.answerPause) { NSApp.terminate(nil) }
    }

    func restart() -> Bool {
        restart(after: Self.answerPause)
        return true
    }

    func showPlayground(at place: PlaygroundPlace?) async -> Bool {
        await PlaygroundWindow.show(model: model, at: place)
    }
}
