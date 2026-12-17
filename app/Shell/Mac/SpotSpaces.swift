import CoreGraphics
import Foundation

enum SpotSpaces {
    private typealias Connection = @convention(c) () -> Int32
    private typealias Displays = @convention(c) (Int32) -> Unmanaged<CFArray>?
    private typealias Windows = @convention(c) (Int32, Int32, CFArray) -> Unmanaged<CFArray>?
    private static let everySpace: Int32 = 7
    private static var library: UnsafeMutableRawPointer? { UnsafeMutableRawPointer(bitPattern: -2) }
    private static let connection = dlsym(library, "CGSMainConnectionID").map { unsafeBitCast($0, to: Connection.self) }
    private static let displays = dlsym(library, "CGSCopyManagedDisplaySpaces").map { unsafeBitCast($0, to: Displays.self) }
    private static let windows = dlsym(library, "CGSCopySpacesForWindows").map { unsafeBitCast($0, to: Windows.self) }

    static func readShown() -> Set<UInt64>? {
        guard let connection, let rows = displays?(connection())?.takeRetainedValue() as? [[String: Any]] else { return nil }
        let shown = rows.compactMap { ($0["Current Space"] as? [String: Any])?["id64"] as? UInt64 }
        return shown.isEmpty ? nil : Set(shown)
    }

    static func readSpaces(of window: UInt32) -> Set<UInt64>? {
        guard let connection, let windows else { return nil }
        return Set(windows(connection(), everySpace, [window] as CFArray)?.takeRetainedValue() as? [UInt64] ?? [])
    }
}
