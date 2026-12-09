import Foundation

@MainActor
protocol ScriptMode: AnyObject {
    init(runs: SpotRuns)
    var run: SpotRun? { get set }
    @discardableResult
    func send(_ call: Call) -> Bool
    func stop(_ call: Call)
    func settle()
    func end()
    func leave()
    func scanned(_ stamp: FileStamp?)
    func runEnded()
    static var keepsState: Bool { get }
    static var answersInApp: Bool { get }
}

extension ScriptMode {
    func stop(_ call: Call) {}

    func settle() {}

    func end() {}

    func leave() {}

    func scanned(_ stamp: FileStamp?) {}

    func runEnded() {}

    static var keepsState: Bool {
        false
    }

    static var answersInApp: Bool {
        false
    }
}
