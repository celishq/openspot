import Foundation
@testable import OpenspotCore

final class FakeReads: MacReads, MacApps, @unchecked Sendable {
    private let lock = NSLock()
    private var frontValue: MacApp?
    private var installedValue: Set<String> = []
    private var accessValue: [String: AccessStatus] = [:]
    private var grantValue: AccessStatus = .allowed
    private var trustValue: AccessStatus = .allowed
    private var answersValue: [String: [String]] = [:]
    private var selectedValue: String?
    private var scriptsValue: [String] = []
    private var openedValue: [String] = []
    private var asksValue: [String] = []
    private var browserValue: String?
    private var canCopyValue = true

    func set(front: String? = nil, installed: Set<String> = [], access: [String: AccessStatus] = [:], grant: AccessStatus = .allowed, trust: AccessStatus = .allowed,
             answers: [String: [String]] = [:], selected: String? = nil, browser: String? = nil, canCopy: Bool = true) {
        lock.withLock {
            canCopyValue = canCopy
            browserValue = browser
            frontValue = front.map { MacApp(id: $0, pid: 1, path: "/Applications/\($0.split(separator: ".").last ?? "").app") }
            installedValue = installed
            accessValue = access
            grantValue = grant
            trustValue = trust
            answersValue = answers
            selectedValue = selected
        }
    }

    var scripts: [String] { lock.withLock { scriptsValue } }
    var opened: [String] { lock.withLock { openedValue } }
    var asks: [String] { lock.withLock { asksValue } }

    func list() async throws -> [MacApp] { [] }
    func quit(_ id: String) async throws {}
    func front() async -> MacApp? { lock.withLock { frontValue } }
    func name(of id: String) -> String? {
        lock.withLock { installedValue.contains(id) ? id.split(separator: ".").last?.capitalized : nil }
    }

    func defaultBrowser() -> String? { lock.withLock { browserValue } }

    func place(of id: String) -> String? {
        lock.withLock { installedValue.contains(id) || id == "com.apple.finder" ? "/Applications/\(id.split(separator: ".").last?.capitalized ?? id).app" : nil }
    }

    func access(to bundleID: String, asks: Bool) async -> AccessStatus {
        lock.withLock {
            asksValue.append("\(bundleID) \(asks)")
            let access = accessValue[bundleID] ?? .allowed
            return access == .unasked && asks ? grantValue : access
        }
    }

    func run(_ script: String) async -> [String]? {
        lock.withLock {
            scriptsValue.append(script)
            return answersValue.first { script.contains($0.key) }?.value
        }
    }

    func open(_ link: URL) async -> Bool {
        lock.withLock { openedValue.append(link.absoluteString) }
        return link.scheme != "unknown"
    }

    func open(_ link: URL, in bundleID: String) async throws {
        try lock.withLock {
            guard installedValue.contains(bundleID) else { throw SpotError.fault("It is not on this Mac.") }
            openedValue.append("\(link.absoluteString) in \(bundleID)")
        }
    }

    func accessibility(asks: Bool) -> AccessStatus {
        lock.withLock {
            asksValue.append("accessibility \(asks)")
            return trustValue == .unasked && asks ? grantValue : trustValue
        }
    }

    func selectedText(of bundleID: String) async -> String? { lock.withLock { bundleID == frontValue?.id ? selectedValue : nil } }
    func canCopy(in bundleID: String) async -> Bool { lock.withLock { canCopyValue } }
}
