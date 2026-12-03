import AppKit
import IOKit
import IOKit.ps
import IOKit.pwr_mgt
import OpenspotCore

@MainActor
final class SpotSystemEvents {
    private var heard: (@MainActor (AppSignal) -> Void)?
    private var power: PowerSample?
    private var powerSource: CFRunLoopSource?
    private var devicePort: IONotificationPortRef?
    private var deviceWatch: io_iterator_t = 0
    private var mounts: NSObjectProtocol?
    private var sleepRoot: io_connect_t = 0
    private var sleepNote: io_object_t = 0
    private var sleepPort: IONotificationPortRef?
    private var sleepAsk: Int?
    private var screens: [(center: NotificationCenter, watch: NSObjectProtocol)] = []
    private static let canSleep: natural_t = 0xE000_0270
    private static let willSleep: natural_t = 0xE000_0280
    private static let sleepEvents = [EventName.macSleep, EventName.macWake, EventName.displaySleep, EventName.displayWake]
    private static let host = mach_host_self()

    static func measureLoad() -> LoadSample {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count) }
        }
        var free: Int32 = 100
        var size = MemoryLayout<Int32>.size
        sysctlbyname("kern.memorystatus_level", &free, &size, nil, 0)
        guard result == KERN_SUCCESS else { return LoadSample(busy: 0, total: 0, memory: Int(100 - free)) }
        let ticks = [info.cpu_ticks.0, info.cpu_ticks.1, info.cpu_ticks.2, info.cpu_ticks.3].map(UInt64.init)
        let idle = ticks[Int(CPU_STATE_IDLE)]
        let total = ticks.reduce(0, +)
        return LoadSample(busy: total - idle, total: total, memory: Int(100 - free))
    }

    func watch(_ watch: MacWatch, _ heard: @escaping @MainActor (AppSignal) -> Void) {
        self.heard = heard
        let context = Unmanaged.passUnretained(self).toOpaque()
        let sources = [
            MacSource(names: [EventName.powerChange], isRunning: { self.powerSource != nil }, start: { self.watchPower(context) }, stop: stopPower),
            MacSource(names: [EventName.diskMount], isRunning: { self.mounts != nil }, start: { self.watchMounts(heard) }, stop: stopMounts),
            MacSource(names: [EventName.deviceConnect], isRunning: { self.devicePort != nil }, start: { self.watchDevices(context) }, stop: stopDevices),
            MacSource(names: Self.sleepEvents, isRunning: { self.sleepPort != nil }, start: { self.watchSleep(context, heard) }, stop: stopSleep)
        ]
        sources.forEach { $0.follow(watch) }
    }

    private func watchPower(_ context: UnsafeMutableRawPointer) {
        power = Self.readPower()
        guard let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let events = Unmanaged<SpotSystemEvents>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { events.powerChanged() }
        }, context)?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        powerSource = source
    }

    func allowSleep() {
        guard let ask = sleepAsk else { return }
        sleepAsk = nil
        IOAllowPowerChange(sleepRoot, ask)
    }

    private func watchSleep(_ context: UnsafeMutableRawPointer, _ heard: @escaping @MainActor (AppSignal) -> Void) {
        sleepRoot = IORegisterForSystemPower(context, &sleepPort, { context, _, message, argument in
            guard let context else { return }
            let events = Unmanaged<SpotSystemEvents>.fromOpaque(context).takeUnretainedValue()
            let ask = Int(bitPattern: argument)
            MainActor.assumeIsolated { events.powerAsked(message, ask) }
        }, &sleepNote)
        guard sleepRoot != 0, let sleepPort else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(sleepPort).takeUnretainedValue(), .commonModes)
        let workspace = NSWorkspace.shared.notificationCenter
        let names = [(workspace, NSWorkspace.screensDidSleepNotification), (workspace, NSWorkspace.screensDidWakeNotification), (NotificationCenter.default, NSApplication.didChangeScreenParametersNotification)]
        screens = names.map { center, name in
            (center, center.addObserver(forName: name, object: nil, queue: .main) { _ in MainActor.assumeIsolated { heard(.displays) } })
        }
    }

    private func powerAsked(_ message: natural_t, _ ask: Int) {
        switch message {
        case Self.canSleep:
            IOAllowPowerChange(sleepRoot, ask)
        case Self.willSleep:
            allowSleep()
            sleepAsk = ask
            heard?(.sleeping)
        default:
            break
        }
    }

    private func stopSleep() {
        allowSleep()
        screens.forEach { $0.center.removeObserver($0.watch) }
        screens = []
        if sleepNote != 0 { IODeregisterForSystemPower(&sleepNote) }
        if sleepRoot != 0 { IOServiceClose(sleepRoot) }
        if let sleepPort { IONotificationPortDestroy(sleepPort) }
        sleepNote = 0
        sleepRoot = 0
        sleepPort = nil
    }

    private func watchMounts(_ heard: @escaping @MainActor (AppSignal) -> Void) {
        mounts = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didMountNotification, object: nil, queue: .main) { note in
            let path = (note.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL)?.path
            MainActor.assumeIsolated { heard(.named(EventName.diskMount, value: path)) }
        }
    }

    private func watchDevices(_ context: UnsafeMutableRawPointer) {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        devicePort = port
        CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(port).takeUnretainedValue(), .defaultMode)
        let result = IOServiceAddMatchingNotification(port, kIOFirstMatchNotification, IOServiceMatching("IOUSBHostDevice"), { context, iterator in
            guard let context else { return }
            let events = Unmanaged<SpotSystemEvents>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { events.devicesConnected(iterator, tells: true) }
        }, context, &deviceWatch)
        if result == KERN_SUCCESS { devicesConnected(deviceWatch, tells: false) }
    }

    private func devicesConnected(_ iterator: io_iterator_t, tells: Bool) {
        while case let device = IOIteratorNext(iterator), device != 0 {
            let name = IORegistryEntryCreateCFProperty(device, "USB Product Name" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String
            IOObjectRelease(device)
            if tells { heard?(.named(EventName.deviceConnect, value: name)) }
        }
    }

    private func powerChanged() {
        let next = Self.readPower()
        guard let event = next.event(after: power) else { return }
        power = next
        heard?(event)
    }

    private static func readPower() -> PowerSample {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return PowerSample(source: "ac", percent: nil) }
        let source = switch IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? {
        case kIOPMBatteryPowerKey?: "battery"
        case kIOPMUPSPowerKey?: "ups"
        default: "ac"
        }
        let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as [CFTypeRef]? ?? []
        let percents = sources.compactMap { source -> Int? in
            guard let facts = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any] else { return nil }
            guard let now = facts[kIOPSCurrentCapacityKey] as? Int, let full = facts[kIOPSMaxCapacityKey] as? Int, full > 0 else { return nil }
            return now * 100 / full
        }
        return PowerSample(source: source, percent: percents.first)
    }

    private func stopMounts() {
        if let mounts { NSWorkspace.shared.notificationCenter.removeObserver(mounts) }
        mounts = nil
    }

    private func stopPower() {
        if let powerSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), powerSource, .defaultMode) }
        powerSource = nil
        power = nil
    }

    private func stopDevices() {
        if deviceWatch != 0 { IOObjectRelease(deviceWatch) }
        deviceWatch = 0
        if let devicePort { IONotificationPortDestroy(devicePort) }
        devicePort = nil
    }
}
