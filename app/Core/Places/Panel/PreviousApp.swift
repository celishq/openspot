import Foundation

public struct PreviousApp<App: Equatable> {
    public private(set) var app: App?
    public private(set) var returnsToOwn = false

    public init() {}

    public mutating func show(over front: App?, own: App) {
        returnsToOwn = front == own
        if front != own { app = front }
    }
}
