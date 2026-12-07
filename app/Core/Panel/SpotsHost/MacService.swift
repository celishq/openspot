import Foundation

@MainActor
public protocol MacService: AnyObject {
    func open(_ url: URL)
    func copy(_ file: URL)
    func allows(_ reason: String) async -> Bool
}

extension MacService {
    public func allows(_ reason: String) async -> Bool {
        true
    }
}
