@MainActor
public protocol UpdateFeed: AnyObject, Sendable {
    var isAutomatic: Bool { get set }
    var isBusy: Bool { get }
    func start()
    func check()
    func download()
    func keep(_ found: FoundUpdate?)
}
