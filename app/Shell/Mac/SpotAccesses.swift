import AppKit
import ApplicationServices
import AVFoundation
import CoreBluetooth
import CoreGraphics
import EventKit
import IOKit.hid
import OpenspotCore
import ServiceManagement

struct SpotAccesses: MacAccesses {
    func status(of access: MacAccess) async -> AccessStatus {
        switch access {
        case .accessibility: AXIsProcessTrusted() ? .allowed : .unasked
        case .automation: .unknown
        case .screen: CGPreflightScreenCaptureAccess() ? .allowed : .denied
        case .calendars: Self.status(of: .event)
        case .reminders: Self.status(of: .reminder)
        case .camera: Self.status(of: .video)
        case .microphone: Self.status(of: .audio)
        case .input: Self.input()
        case .bluetooth: Self.bluetooth()
        case .helper: Self.helper()
        }
    }

    func ask(for access: MacAccess) async -> AccessStatus? {
        let isUnasked = await status(of: access) == .unasked
        switch access {
        case .screen:
            _ = CGRequestScreenCaptureAccess()
            await Self.open(access)
        case .calendars where isUnasked:
            await Self.activate()
            let store = EKEventStore()
            let granted = try? await store.requestFullAccessToEvents()
            return await answer(of: access, granted: granted, holding: store)
        case .reminders where isUnasked:
            await Self.activate()
            let store = EKEventStore()
            let granted = try? await store.requestFullAccessToReminders()
            return await answer(of: access, granted: granted, holding: store)
        case .camera where isUnasked:
            return await AVCaptureDevice.requestAccess(for: .video) ? .allowed : .denied
        case .microphone where isUnasked:
            return await AVCaptureDevice.requestAccess(for: .audio) ? .allowed : .denied
        case .bluetooth where isUnasked:
            _ = try? await SpotBluetooth().answer(BluetoothAsk(kind: .devices, seconds: 1))
            return await status(of: access)
        case .input where isUnasked:
            _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        default:
            await Self.open(access)
        }
        return nil
    }

    private func answer(of access: MacAccess, granted: Bool?, holding store: EKEventStore) async -> AccessStatus? {
        if granted == true { return .allowed }
        let entity: EKEntityType = access == .calendars ? .event : .reminder
        let status = withExtendedLifetime(store) { Self.status(of: entity) }
        guard status == .unasked else { return status }
        await Self.open(access)
        return nil
    }

    @MainActor
    private static func activate() {
        NSApp.activate(ignoringOtherApps: true)
    }

    @MainActor
    private static func open(_ access: MacAccess) async {
        guard let pane = access.pane else { return }
        activate()
        let front = NSWorkspace.OpenConfiguration()
        front.activates = true
        _ = try? await NSWorkspace.shared.open(pane, configuration: front)
    }

    private static func status(of entity: EKEntityType) -> AccessStatus {
        switch EKEventStore.authorizationStatus(for: entity) {
        case .fullAccess: .allowed
        case .notDetermined: .unasked
        default: .denied
        }
    }

    private static func status(of media: AVMediaType) -> AccessStatus {
        switch AVCaptureDevice.authorizationStatus(for: media) {
        case .authorized: .allowed
        case .notDetermined: .unasked
        default: .denied
        }
    }

    private static func bluetooth() -> AccessStatus {
        switch CBCentralManager.authorization {
        case .allowedAlways: .allowed
        case .notDetermined: .unasked
        default: .denied
        }
    }

    private static func input() -> AccessStatus {
        switch IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) {
        case kIOHIDAccessTypeGranted: .allowed
        case kIOHIDAccessTypeDenied: .denied
        default: .unasked
        }
    }

    private static func helper() -> AccessStatus {
        guard let daemon = PowerDaemon.readForApp() else { return .unknown }
        return switch SMAppService.daemon(plistName: daemon.plist).status {
        case .enabled: .allowed
        case .requiresApproval: .denied
        case .notRegistered: .unasked
        default: .unknown
        }
    }
}
