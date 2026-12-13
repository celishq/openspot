import Foundation

public protocol MacBluetooth: Sendable {
    func answer(_ ask: BluetoothAsk) async throws -> BluetoothAnswer
}
