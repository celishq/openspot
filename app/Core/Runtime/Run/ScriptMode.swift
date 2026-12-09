import Foundation

@MainActor
protocol ScriptMode: AnyObject {
    init(runs: SpotRuns)
    var run: SpotRun? { get set }
    @discardableResult
    func send(_ call: Call) -> Bool
    func stop(_ call: Call)
    func tell(_ message: Message) -> Bool
    func settle()
    func end()
    func leave()
    func scanned(_ stamp: FileStamp?)
    func runEnded()
    static var answersInApp: Bool { get }
}

extension ScriptMode {
    func stop(_ call: Call) {}

    func tell(_ message: Message) -> Bool {
        false
    }

    func settle() {}

    func end() {}

    func leave() {}

    func scanned(_ stamp: FileStamp?) {}

    func runEnded() {}

    static var answersInApp: Bool {
        false
    }
}
