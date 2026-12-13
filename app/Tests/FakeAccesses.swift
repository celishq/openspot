import Foundation
@testable import OpenspotCore

final class FakeAccesses: MacAccesses, @unchecked Sendable {
    private let lock = NSLock()
    private var statusValues: [MacAccess: AccessStatus]
    private var readValues: [MacAccess] = []
    private var held: Set<MacAccess> = []
    private var holding: [MacAccess: [CheckedContinuation<Void, Never>]] = [:]

    init(_ statuses: [MacAccess: AccessStatus] = [:]) {
        statusValues = statuses
    }

    private var askValues: [MacAccess] = []
    private var answerValues: [MacAccess: AccessStatus] = [:]
    private var lagging: Set<MacAccess> = []

    var reads: [MacAccess] { lock.withLock { readValues } }
    var asks: [MacAccess] { lock.withLock { askValues } }

    func ask(for access: MacAccess) async -> AccessStatus? {
        lock.withLock {
            askValues.append(access)
            guard let answer = answerValues[access] else { return nil }
            if !lagging.contains(access) { statusValues[access] = answer }
            return answer
        }
    }

    func answer(_ access: MacAccess, with status: AccessStatus, lags: Bool = false) {
        lock.withLock {
            answerValues[access] = status
            if lags { lagging.insert(access) }
        }
    }

    func set(_ access: MacAccess, to status: AccessStatus) {
        lock.withLock { statusValues[access] = status }
    }

    func hold(_ access: MacAccess) {
        lock.withLock { _ = held.insert(access) }
    }

    func release(_ access: MacAccess) {
        let waiting = lock.withLock {
            held.remove(access)
            return holding.removeValue(forKey: access) ?? []
        }
        waiting.forEach { $0.resume() }
    }

    func status(of access: MacAccess) async -> AccessStatus {
        if lock.withLock({ held.contains(access) }) {
            await withCheckedContinuation { (waiting: CheckedContinuation<Void, Never>) in
                let isHeld = lock.withLock {
                    guard held.contains(access) else { return false }
                    holding[access, default: []].append(waiting)
                    return true
                }
                if !isHeld { waiting.resume() }
            }
        }
        return lock.withLock {
            readValues.append(access)
            return statusValues[access] ?? .allowed
        }
    }
}
