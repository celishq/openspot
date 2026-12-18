import CoreGraphics

@MainActor
public struct HubListRows {
    let count: @MainActor () -> Int
    let index: @MainActor (CGPoint) -> Int?
    let frame: @MainActor (Int) -> CGRect?

    public init(count: @escaping @MainActor () -> Int, index: @escaping @MainActor (CGPoint) -> Int?, frame: @escaping @MainActor (Int) -> CGRect?) {
        self.count = count
        self.index = index
        self.frame = frame
    }

    static let none = HubListRows(count: { 0 }, index: { _ in nil }, frame: { _ in nil })
}
