import AppKit
import OpenspotCore

struct SpotDisplays: MacDisplays {
    private typealias Configure = @convention(c) (CGDisplayConfigRef, CGDirectDisplayID, Bool) -> Int32

    private static let configure = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGSConfigureDisplayEnabled").map { unsafeBitCast($0, to: Configure.self) }
    @MainActor private static var names: [CGDirectDisplayID: String] = [:]
    private static let nameLimit = 32
    private static let screenNumber = NSDeviceDescriptionKey("NSScreenNumber")

    func active() -> [MacDisplay] {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        if Self.names.count > Self.nameLimit { Self.names = [:] }
        for screen in NSScreen.screens {
            if let id = (screen.deviceDescription[Self.screenNumber] as? NSNumber)?.uint32Value { Self.names[id] = screen.localizedName }
        }
        return ids.prefix(Int(count)).map { MacDisplay(id: $0, name: Self.names[$0] ?? "Display \($0)", isAsleep: CGDisplayIsAsleep($0) != 0) }
    }

    func turn(_ id: UInt32, on: Bool) -> Bool {
        guard let configure = Self.configure else { return false }
        var configuration: CGDisplayConfigRef?
        guard CGBeginDisplayConfiguration(&configuration) == .success, let configuration else { return false }
        guard configure(configuration, id, on) == CGError.success.rawValue else {
            CGCancelDisplayConfiguration(configuration)
            return false
        }
        return CGCompleteDisplayConfiguration(configuration, .forSession) == .success
    }
}
