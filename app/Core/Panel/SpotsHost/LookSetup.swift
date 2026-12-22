import Foundation

@MainActor
public protocol LookSetup: AnyObject {
    var pictureLabels: @Sendable (URL) async -> [String: Double] { get }
    var pictureLift: @Sendable (URL, URL) async -> Bool { get }
    func show(_ skin: Skin, on id: String)
    func warm(_ skin: Skin?, cards: [String: Skin]) async
    func gather(_ look: Look) async
    func dropGathered()
    func keepWornPictures()
}

extension LookSetup {
    public var pictureLabels: @Sendable (URL) async -> [String: Double] { { _ in [:] } }
    public var pictureLift: @Sendable (URL, URL) async -> Bool { { _, _ in false } }
    public func show(_ skin: Skin, on id: String) {}
    public func warm(_ skin: Skin?, cards: [String: Skin]) async {}
    public func gather(_ look: Look) async {}
    public func dropGathered() {}
    public func keepWornPictures() {}
}
