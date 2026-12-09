import Foundation

@MainActor
public final class SpotProcess: Identifiable {
    public let id = UUID()
    public let title: String
    let script: ScriptProcess
    let link: CallLink
    let first: Call?
    var server: SpotServer?

    init(script: ScriptProcess, link: CallLink, first: Call?, title: String) {
        self.script = script
        self.link = link
        self.first = first
        self.title = title
    }

    nonisolated deinit {}

    public var isAct: Bool {
        first?.isAct == true
    }

    var isServing: Bool {
        server?.isOver == false
    }

    var works: Bool {
        isAct && first?.isStopped == false && server == nil
    }

    func stop() {
        script.stop()
    }
}
