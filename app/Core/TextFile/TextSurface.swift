import Foundation

@MainActor
public protocol TextSurface: AnyObject {
    var text: NSString { get }
    func show(_ text: NSString)
    func apply(_ change: TextChange)
}
