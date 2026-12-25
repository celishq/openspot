import AppKit
import OpenspotCore

@MainActor
final class SpotMac: MacEvents {
    private var observers: [NSObjectProtocol] = []
    private var lockObservers: [NSObjectProtocol] = []
    private var frontObserver: NSObjectProtocol?
    private var heard: (@MainActor (AppSignal) -> Void)?
    private var isLocked = false
    private let system = SpotSystemEvents()
    private let calendars = SpotCalendarEvents()
    private let windows = SpotWindows()
    let front = SpotFrontApp()

    nonisolated var mac: Mac {
        Mac(
            calendar: SpotCalendarApp(),
            reminders: SpotRemindersApp(),
            clipboard: SpotClipboard(front: front),
            apps: SpotApps(frontApp: { nil }),
            windows: windows,
            screen: SpotScreen(),
            translation: SpotTranslation(),
            images: SpotImages(),
            links: SpotLinks(),
            events: self,
            power: SpotPower(),
            bluetooth: SpotBluetooth(),
            displays: SpotDisplays(),
            accesses: SpotAccesses(),
            login: { AppLogin.item },
            link: { AppCommandLink.item },
            skill: { Bundle.main.url(forResource: "Skills/openspot", withExtension: nil).map { AgentSkill(spots: SpotsFolder.standard().url, target: $0) } },
            pickColor: { await SpotColorPick.pick() },
            pickFolder: { await FileDialog.folder() },
            openText: { await SpotTextEditor.open($0) },
            openFiles: { urls in
                for url in urls {
                    guard await NSWorkspace.shared.opens(url) else {
                        throw SpotError.fault("macOS did not open \(url.isFileURL ? url.path : url.absoluteString).")
                    }
                }
            },
            revealFiles: { NSWorkspace.shared.activateFileViewerSelecting($0) }
        )
    }

    var clipboardCount: Int {
        SpotClipboard().count()
    }

    var frontApp: MacApp? {
        NSWorkspace.shared.frontmostApplication.flatMap(MacApp.front)
    }

    var idleSeconds: TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }

    var inputIdleSeconds: TimeInterval {
        CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: CGEventType(rawValue: ~0)!)
    }

    func readDisplays() -> [MacDisplay] {
        SpotDisplays().active()
    }

    func allowSleep() {
        system.allowSleep()
    }

    func measureLoad() -> LoadSample {
        SpotSystemEvents.measureLoad()
    }

    func listen(_ heard: @escaping @MainActor (AppSignal) -> Void) {
        self.heard = heard
        let center = NSWorkspace.shared.notificationCenter
        let screens = DistributedNotificationCenter.default()
        observers.forEach(center.removeObserver)
        lockObservers.forEach(screens.removeObserver)
        lockObservers = [
            screens.addObserver(forName: SpotSession.locked, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.isLocked = true
                    heard(.away)
                }
            },
            screens.addObserver(forName: SpotSession.unlocked, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.isLocked = false
                    heard(.back)
                }
            }
        ]
        observers = [
            center.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { heard(.away) }
            },
            center.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { heard(.away) }
            },
            center.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { heard(.back) }
            },
            center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { heard(.wake) }
            },
            center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { heard(.sleep) }
            },
            center.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    if self?.isLocked == false { heard(.back) }
                    heard(.named(EventName.screenWake, value: nil))
                }
            }
        ]
    }

    func watch(_ watch: MacWatch) {
        guard let heard else { return }
        system.watch(watch, heard)
        calendars.watch(watch, heard)
        MacSource(names: [EventName.frontApp, EventName.clipboard], isRunning: { self.frontObserver != nil }, start: { self.watchFront(heard) }, stop: stopFront).follow(watch)
        MacSource(names: [EventName.windowOpen, EventName.windowClose], isRunning: { self.windows.isWatched }, start: { self.windows.watch(heard) }, stop: windows.stopWatch).follow(watch)
    }

    private func watchFront(_ heard: @escaping @MainActor (AppSignal) -> Void) {
        frontObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
            let value = app.bundleIdentifier ?? app.localizedName
            MainActor.assumeIsolated { heard(.named(EventName.frontApp, value: value)) }
        }
    }

    private func stopFront() {
        if let frontObserver { NSWorkspace.shared.notificationCenter.removeObserver(frontObserver) }
        frontObserver = nil
    }
}
