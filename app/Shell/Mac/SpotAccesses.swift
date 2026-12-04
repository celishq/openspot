import AppKit
import ApplicationServices
import AVFoundation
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
        case .helper: Self.helper()
        }
    }

    func ask(for access: MacAccess) async -> Bool {
        let isUnasked = await status(of: access) == .unasked
        switch access {
        case .screen:
            _ = CGRequestScreenCaptureAccess()
            await Self.open(access)
        case .calendars where isUnasked:
            await Self.activate()
            let store = EKEventStore()
            _ = try? await store.requestFullAccessToEvents()
            return await answered(access, holding: store)
        case .reminders where isUnasked:
            await Self.activate()
            let store = EKEventStore()
            _ = try? await store.requestFullAccessToReminders()
            return await answered(access, holding: store)
        case .camera where isUnasked:
            _ = await AVCaptureDevice.requestAccess(for: .video)
            return true
        case .microphone where isUnasked:
            _ = await AVCaptureDevice.requestAccess(for: .audio)
            return true
        case .input where isUnasked:
            _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        default:
            await Self.open(access)
        }
        return false
    }

    private func answered(_ access: MacAccess, holding store: EKEventStore) async -> Bool {
        let entity: EKEntityType = access == .calendars ? .event : .reminder
        let isAnswered = withExtendedLifetime(store) { Self.status(of: entity) != .unasked }
        if !isAnswered { await Self.open(access) }
        return isAnswered
    }

    @MainActor
    private static func activate() {
        NSApp.activate(ignoringOtherApps: true)
    }

    @MainActor
    private static func open(_ access: MacAccess) {
        if let pane = access.pane { NSWorkspace.shared.open(pane) }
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
