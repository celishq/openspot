import Foundation

public protocol MacReads: Sendable {
    func front() async -> FrontApp?
    func name(of bundleID: String) -> String?
    func place(of bundleID: String) -> String?
    func defaultBrowser() -> String?
    func access(to bundleID: String, asks: Bool) async -> AccessStatus
    func open(_ link: URL) async -> Bool
    func run(_ script: String) async -> [String]?
    func accessibility(asks: Bool) -> AccessStatus
    func selectedText(of bundleID: String) async -> String?
    func canCopy(in bundleID: String) async -> Bool
}
