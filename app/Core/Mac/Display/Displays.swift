import Foundation

@MainActor
public struct Displays {
    struct Off: Equatable, Codable, Sendable {
        let name: String
        let at: Date
    }

    static let settle: TimeInterval = 5

    private let mac: any MacDisplays
    private let file: KeptFile<[String: Off]>
    private let clock: RunClock

    public init(mac: any MacDisplays, file: URL?, clock: RunClock = RunClock()) {
        self.mac = mac
        self.file = KeptFile(url: file)
        self.clock = clock
    }

    public func read() -> [DisplayState] {
        let active = mac.active()
        let off = settled(readOff(), active: active)
        let lit = active.filter { off[String($0.id)] == nil }.map { DisplayState(id: $0.id, name: $0.name, isOn: true) }
        let dark = off.compactMap { key, entry in UInt32(key).map { DisplayState(id: $0, name: entry.name, isOn: false) } }
        return (lit + dark).sorted { ($0.name, $0.id) < ($1.name, $1.id) }
    }

    nonisolated static func unknown(_ id: String) -> SpotError {
        SpotError.fault("No display has the id \(id). Run `openspot display list` for the ids.")
    }

    public func turnOff(_ id: UInt32) throws {
        let states = read()
        let display = try Self.display(id, in: states)
        guard display.isOn else { return }
        guard states.filter(\.isOn).count > 1 else { throw SpotError.fault("\(display.name) is the only display that is on, so it stays on.") }
        guard mac.turn(id, on: false) else { throw SpotError.fault("Openspot could not turn off \(display.name). Try again.") }
        var off = readOff()
        off[String(id)] = Off(name: display.name, at: clock.now())
        file.write(off)
    }

    public func turnOn(_ id: UInt32) throws {
        let display = try Self.display(id, in: read())
        guard !display.isOn else { return }
        guard mac.turn(id, on: true) else {
            throw SpotError.fault("Openspot could not turn on \(display.name). Unplug its cable and plug it in again to bring it back.")
        }
    }

    public func restore() {
        for key in readOff().keys { _ = UInt32(key).map { mac.turn($0, on: true) } }
    }

    private static func display(_ id: UInt32, in states: [DisplayState]) throws -> DisplayState {
        guard let display = states.first(where: { $0.id == id }) else { throw unknown(String(id)) }
        return display
    }

    private func readOff() -> [String: Off] {
        file.read(or: [:]) ?? [:]
    }

    private func settled(_ off: [String: Off], active: [MacDisplay]) -> [String: Off] {
        let time = clock.now()
        let lit = Set(active.map { String($0.id) })
        let kept = off.filter { !lit.contains($0.key) || time.timeIntervalSince($0.value.at) <= Self.settle }
        if kept.count != off.count { file.write(kept) }
        return kept
    }
}
