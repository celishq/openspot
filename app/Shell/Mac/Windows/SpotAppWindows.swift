import ApplicationServices
import OpenspotCore

final class SpotAppWindows {
    private static let tries = 10
    private static let pause: CFTimeInterval = 0.5
    let pid: pid_t
    private let app: String
    private let element: AXUIElement
    private let told: (WindowChange) -> Void
    private var observer: AXObserver?
    private var windows: [(element: AXUIElement, number: CGWindowID, kind: WindowKind)] = []
    private var retry: CFRunLoopTimer?

    init(pid: pid_t, app: String, told: @escaping (WindowChange) -> Void) {
        self.pid = pid
        self.app = app
        self.told = told
        element = SpotWindowElement.app(pid)
    }

    func start(isNew: Bool, try count: Int = 1) {
        retry = nil
        guard let observer = made() else { return }
        let error = AXObserverAddNotification(observer, element, kAXWindowCreatedNotification as CFString, Unmanaged.passUnretained(self).toOpaque())
        guard error == .success || error == .notificationAlreadyRegistered else {
            guard error == .cannotComplete, count < Self.tries else { return }
            let timer = CFRunLoopTimerCreateWithHandler(nil, CFAbsoluteTimeGetCurrent() + Self.pause, 0, 0, 0) { [weak self] _ in self?.start(isNew: isNew, try: count + 1) }
            retry = timer
            CFRunLoopAddTimer(CFRunLoopGetCurrent(), timer, .commonModes)
            return
        }
        look(tells: isNew)
    }

    func look(tells: Bool = false) {
        guard SpotSession.readIsOpen() else { return }
        SpotWindowElement.windows(of: element).windows.forEach { take($0.element, tells: tells) }
    }

    func stop(tells: Bool) {
        if let retry { CFRunLoopTimerInvalidate(retry) }
        retry = nil
        if let observer { CFRunLoopRemoveSource(CFRunLoopGetCurrent(), AXObserverGetRunLoopSource(observer), .commonModes) }
        observer = nil
        let left = windows
        windows = []
        guard tells else { return }
        left.forEach { told(.closed($0.number, $0.kind, app: app)) }
    }

    private func made() -> AXObserver? {
        if let observer { return observer }
        let heard: AXObserverCallback = { _, element, name, context in
            guard let context else { return }
            let app = Unmanaged<SpotAppWindows>.fromOpaque(context).takeUnretainedValue()
            if name as String == kAXWindowCreatedNotification { app.take(element, tells: true) } else { app.drop(element) }
        }
        guard AXObserverCreate(pid, heard, &observer) == .success, let observer else { return nil }
        CFRunLoopAddSource(CFRunLoopGetCurrent(), AXObserverGetRunLoopSource(observer), .commonModes)
        return observer
    }

    private func take(_ window: AXUIElement, tells: Bool) {
        let read = SpotWindowElement(element: window)
        guard let observer, !windows.contains(where: { CFEqual($0.element, window) }), SpotSession.readIsOpen(), let number = read.readNumber() else { return }
        let kind = read.readKind()
        guard AXObserverAddNotification(observer, window, kAXUIElementDestroyedNotification as CFString, Unmanaged.passUnretained(self).toOpaque()) == .success else { return }
        windows.append((window, number, kind))
        told(.opened(number, kind, app: app, isNew: tells))
    }

    private func drop(_ window: AXUIElement) {
        guard let index = windows.firstIndex(where: { CFEqual($0.element, window) }) else { return }
        let gone = windows.remove(at: index)
        guard SpotSession.readIsOpen() else { return }
        told(.closed(gone.number, gone.kind, app: app))
    }
}
