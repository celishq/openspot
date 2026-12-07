import Foundation

@MainActor
public protocol PictureWarmup: AnyObject {
    func readAhead(_ looks: [Peek.Look])
    func peekHeight(of peek: Peek) -> CGFloat?
    func prepare(_ items: [SpotItem], glyphs: [String]) async
    func prepareCards(glyphs: [String])
}

extension PictureWarmup {
    public func readAhead(_ looks: [Peek.Look]) {}

    public func peekHeight(of peek: Peek) -> CGFloat? {
        nil
    }
}
