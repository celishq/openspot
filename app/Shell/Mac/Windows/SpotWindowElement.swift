import ApplicationServices
import OpenspotCore

@_silgen_name("_AXUIElementGetWindow")
private func windowNumber(_ element: AXUIElement, _ number: UnsafeMutablePointer<CGWindowID>) -> AXError

struct SpotWindowElement {
    private static let timeout: Float = 1
    let element: AXUIElement

    static func app(_ pid: pid_t) -> AXUIElement {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)
        return app
    }

    static func windows(of app: AXUIElement) -> (windows: [SpotWindowElement], error: AXError) {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &value)
        return ((value as? [AXUIElement] ?? []).map(SpotWindowElement.init), error == .noValue ? .success : error)
    }

    func readNumber() -> CGWindowID? {
        var number: CGWindowID = 0
        return windowNumber(element, &number) == .success && number != 0 ? number : nil
    }

    func readKind() -> WindowKind {
        WindowKind(role: read(kAXRoleAttribute), subrole: read(kAXSubroleAttribute))
    }

    func read<Value>(_ name: String) -> Value? {
        readRaw(name) as? Value
    }

    func readRaw(_ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
}
