import AppKit
import ApplicationServices
import CoreServices
import OpenspotCore
import Synchronization

struct SpotReads: MacReads {
    private static let queue = DispatchQueue(label: "openspot.reads")
    private static let accessQueue = DispatchQueue(label: "openspot.reads.access", attributes: .concurrent)
    private static let accessLimit: TimeInterval = 2
    private static let timeout: Float = 1
    private static let page = URL(string: "https://example.com")!

    let frontApp: @MainActor @Sendable () -> FrontApp?

    func front() async -> FrontApp? {
        await MainActor.run { frontApp() }
    }

    func defaultBrowser() -> String? {
        NSWorkspace.shared.urlForApplication(toOpen: Self.page).flatMap { Bundle(url: $0)?.bundleIdentifier }
    }

    func name(of bundleID: String) -> String? {
        guard let place = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return (FileManager.default.displayName(atPath: place.path) as NSString).deletingPathExtension
    }

    func place(of bundleID: String) -> String? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)?.path
    }

    func access(to bundleID: String, asks: Bool) async -> AccessStatus {
        guard !asks else { return await Self.off { Self.access(to: bundleID, asks: true) } }
        let answer = Mutex<CheckedContinuation<AccessStatus, Never>?>(nil)
        let finish: @Sendable (AccessStatus) -> Void = { status in answer.withLock { $0.take() }?.resume(returning: status) }
        return await withCheckedContinuation { done in
            answer.withLock { $0 = done }
            Self.accessQueue.async { finish(Self.access(to: bundleID, asks: false)) }
            Self.accessQueue.asyncAfter(deadline: .now() + Self.accessLimit) { finish(.unknown) }
        }
    }

    func open(_ link: URL) async -> Bool {
        await MainActor.run { NSWorkspace.shared.open(link) }
    }

    func run(_ script: String) async -> [String]? {
        await Self.off { Self.run(script) }
    }

    func accessibility(asks: Bool) -> AccessStatus {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": asks] as CFDictionary) ? .allowed : .unasked
    }

    func selectedText(of bundleID: String) async -> String? {
        guard let pid = await MainActor.run(body: { NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.processIdentifier }) else { return nil }
        return await Self.off { Self.selectedText(of: pid) }
    }

    func canCopy(in bundleID: String) async -> Bool {
        guard let pid = await MainActor.run(body: { NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.processIdentifier }) else { return false }
        return await Self.off { Self.canCopy(in: pid) }
    }

    private static func off<Value: Sendable>(_ work: @escaping @Sendable () -> Value) async -> Value {
        await withCheckedContinuation { done in
            queue.async { done.resume(returning: autoreleasepool(invoking: work)) }
        }
    }

    private static func access(to bundleID: String, asks: Bool) -> AccessStatus {
        var target = AEAddressDesc()
        let id = Array(bundleID.utf8)
        guard AECreateDesc(DescType(typeApplicationBundleID), id, id.count, &target) == noErr else { return .unknown }
        defer { AEDisposeDesc(&target) }
        return switch Int(AEDeterminePermissionToAutomateTarget(&target, AEEventClass(kCoreEventClass), AEEventID(kAEGetData), asks)) {
        case Int(noErr): .allowed
        case errAEEventNotPermitted: .denied
        case errAEEventWouldRequireUserConsent: .unasked
        default: .unknown
        }
    }

    private static func run(_ script: String) -> [String]? {
        var error: NSDictionary?
        guard let result = NSAppleScript(source: script)?.executeAndReturnError(&error), error == nil else { return nil }
        guard result.descriptorType == typeAEList else { return result.stringValue.map { [$0] } }
        return result.numberOfItems == 0 ? [] : (1...result.numberOfItems).compactMap { result.atIndex($0)?.stringValue }
    }

    private static func selectedText(of pid: pid_t) -> String? {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        var text: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focused as! AXUIElement, kAXSelectedTextAttribute as CFString, &text) == .success else { return nil }
        return text as? String
    }

    private static func canCopy(in pid: pid_t) -> Bool {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)
        guard let bar = element(app, kAXMenuBarAttribute) else { return true }
        let items = children(of: bar).lazy.flatMap(children).flatMap(children)
        guard let copy = items.first(where: { character(of: $0) == "C" && modifiers(of: $0) == 0 }) else { return true }
        var enabled: CFTypeRef?
        guard AXUIElementCopyAttributeValue(copy, kAXEnabledAttribute as CFString, &enabled) == .success else { return true }
        return (enabled as? Bool) ?? true
    }

    private static func element(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(parent, attribute as CFString, &value) == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func children(of element: AXUIElement) -> [AXUIElement] {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value) == .success else { return [] }
        return (value as? [AXUIElement]) ?? []
    }

    private static func character(of item: AXUIElement) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(item, kAXMenuItemCmdCharAttribute as CFString, &value) == .success else { return nil }
        return (value as? String)?.uppercased()
    }

    private static func modifiers(of item: AXUIElement) -> Int? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(item, kAXMenuItemCmdModifiersAttribute as CFString, &value) == .success else { return nil }
        return (value as? NSNumber)?.intValue
    }
}
