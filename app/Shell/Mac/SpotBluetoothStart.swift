import CoreBluetooth
import Foundation

final class SpotBluetoothStart: NSObject, CBCentralManagerDelegate, @unchecked Sendable {
    private static let limit: TimeInterval = 5

    private let queue = DispatchQueue(label: "openspot.bluetooth.start")
    private var central: CBCentralManager?
    private var waiting: CheckedContinuation<Void, Never>?

    func finish() async {
        await withCheckedContinuation { continuation in
            queue.async {
                self.waiting = continuation
                self.central = CBCentralManager(delegate: self, queue: self.queue, options: [CBCentralManagerOptionShowPowerAlertKey: false])
                self.queue.asyncAfter(deadline: .now() + Self.limit) { self.end() }
            }
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central.state != .unknown, central.state != .resetting else { return }
        end()
    }

    private func end() {
        waiting?.resume()
        waiting = nil
        central = nil
    }
}
