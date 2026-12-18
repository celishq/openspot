import CoreGraphics
import Foundation

@MainActor
final class PictureCache {
    private final class Entry {
        let value: any Sendable

        init(_ value: any Sendable) {
            self.value = value
        }
    }

    private let entries = NSCache<NSString, Entry>()
    private var loads: [String: Task<(any Sendable)?, Never>] = [:]

    init(byteLimit: Int) {
        entries.totalCostLimit = byteLimit
    }

    func cached<Value: Sendable>(_ name: String, as type: Value.Type = Value.self) -> Value? {
        entries.object(forKey: name as NSString)?.value as? Value
    }

    func value<Value: Sendable>(_ name: String, cost: (Value) -> Int, load: () -> Task<Value?, Never>) async -> Value? {
        if let value = cached(name, as: Value.self) { return value }
        if let running = loads[name] { return await running.value as? Value }
        let task = load()
        loads[name] = Task { await task.value }
        let value = await task.value
        loads[name] = nil
        if let value { entries.setObject(Entry(value), forKey: name as NSString, cost: cost(value)) }
        return value
    }

    func image(_ name: String, load: () -> Task<CGImage?, Never>) async -> CGImage? {
        await value(name, cost: { $0.bytesPerRow * $0.height }, load: load)
    }
}
