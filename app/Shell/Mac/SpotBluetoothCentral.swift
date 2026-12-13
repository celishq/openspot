import CoreBluetooth
import Foundation
import OpenspotCore

final class SpotBluetoothCentral: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate, @unchecked Sendable {
    private enum Outcome: Sendable {
        case value(Data)
        case failure(String)
    }

    private final class Link {
        let peripheral: CBPeripheral
        var characteristics: [CBUUID: CBCharacteristic] = [:]
        var servicesLeft = 0
        var isReady = false
        var ready: [Once<Bool>] = []
        var reads: [CBUUID: [Once<Outcome>]] = [:]
        var writes: [CBUUID: [Once<Outcome>]] = [:]

        init(_ peripheral: CBPeripheral) {
            self.peripheral = peripheral
        }

        func fail(_ words: String) {
            (Array(reads.values.joined()) + Array(writes.values.joined())).forEach { $0.give(.failure(words)) }
            reads = [:]
            writes = [:]
            characteristics = [:]
            isReady = false
        }
    }

    private static let stateLimit: TimeInterval = 5
    private static let grantLimit: TimeInterval = 60
    private static let connectLimit: TimeInterval = 8
    private static let valueLimit: TimeInterval = 3
    private static let noLink = "It did not connect in 8 seconds."
    private static let noValue = "It did not answer in 3 seconds."
    private static let dropped = "It dropped the link."

    private let queue = DispatchQueue(label: "openspot.bluetooth")
    private var central: CBCentralManager?
    private var links: [UUID: Link] = [:]
    private var states: [Once<CBManagerState>] = []
    private var seeks: [UUID: [Once<Bool>]] = [:]
    private var found: [UUID: BluetoothDevice]?
    private var scanned: [CBUUID]?

    func answer(_ ask: BluetoothAsk) async -> BluetoothAnswer {
        if let fault = await fault() { return BluetoothAnswer(fault: fault) }
        let devices: [String]
        switch ask {
        case .devices(let services, let seconds): return BluetoothAnswer(devices: await self.devices(advertising: services, for: seconds))
        case .read(let ids, _), .write(let ids, _): devices = ids
        }
        let values = await withTaskGroup(of: (Int, [BluetoothValue]).self) { group in
            for (index, device) in devices.enumerated() {
                group.addTask { (index, await self.values(of: device, ask)) }
            }
            var all: [(Int, [BluetoothValue])] = []
            for await part in group { all.append(part) }
            return all.sorted { $0.0 < $1.0 }.flatMap(\.1)
        }
        return BluetoothAnswer(values: values)
    }

    private func fault() async -> String? {
        let limit = CBCentralManager.authorization == .notDetermined ? Self.grantLimit : Self.stateLimit
        let state: CBManagerState = await wait(limit, late: .unknown) { once in
            if self.central == nil { self.central = CBCentralManager(delegate: self, queue: self.queue) }
            if let state = self.central?.state, state != .unknown, state != .resetting { return once.give(state) }
            self.states = self.states.filter { !$0.isDone } + [once]
        }
        return switch state {
        case .poweredOn: nil
        case .unauthorized: "Openspot may not use Bluetooth. Allow it in System Settings › Privacy & Security › Bluetooth, then run the call again."
        case .poweredOff: "Bluetooth is off. Turn it on in Control Center, then run the call again."
        case .unsupported: "This Mac has no Bluetooth LE."
        default: "Bluetooth did not start. Run the call again."
        }
    }

    private func values(of device: String, _ ask: BluetoothAsk) async -> [BluetoothValue] {
        let names = switch ask {
        case .devices: [String]()
        case .read(_, let characteristics): characteristics
        case .write(_, let writes): writes.map(\.characteristic)
        }
        guard let id = UUID(uuidString: device), await connect(id) else {
            return names.map { BluetoothValue(device: device, characteristic: $0, failure: Self.noLink) }
        }
        var values: [BluetoothValue] = []
        if case .write(_, let writes) = ask {
            for write in writes {
                var outcome = await self.write(write, to: id)
                if case .failure(Self.noValue) = outcome {
                    await drop(id)
                    outcome = await connect(id) ? await self.write(write, to: id) : .failure(Self.noLink)
                }
                values.append(Self.value(outcome, of: write.characteristic, device: device))
            }
        } else {
            for name in names {
                values.append(Self.value(await read(name, of: id), of: name, device: device))
            }
        }
        return values
    }

    private static func value(_ outcome: Outcome, of characteristic: String, device: String) -> BluetoothValue {
        switch outcome {
        case .value(let bytes): BluetoothValue(device: device, characteristic: characteristic, value: bytes.hex)
        case .failure(let words): BluetoothValue(device: device, characteristic: characteristic, failure: words)
        }
    }

    private func connect(_ id: UUID) async -> Bool {
        let isLinked = await wait(Self.connectLimit, late: false) { once in
            guard let central = self.central else { return once.give(false) }
            if let link = self.links[id] {
                if link.isReady, link.peripheral.state == .connected { return once.give(true) }
                link.ready = link.ready.filter { !$0.isDone } + [once]
                if link.peripheral.state == .disconnected { central.connect(link.peripheral) }
            } else if let peripheral = central.retrievePeripherals(withIdentifiers: [id]).first {
                self.link(peripheral, for: [once])
            } else {
                self.seeks[id, default: []].append(once)
                self.scan()
            }
        }
        if !isLinked { await drop(id) }
        return isLinked
    }

    private func link(_ peripheral: CBPeripheral, for ready: [Once<Bool>]) {
        let link = Link(peripheral)
        link.ready = ready
        links[peripheral.identifier] = link
        peripheral.delegate = self
        central?.connect(peripheral)
    }

    private func read(_ name: String, of id: UUID) async -> Outcome {
        await wait(Self.valueLimit, late: .failure(Self.noValue)) { once in
            let uuid = CBUUID(string: name)
            guard let link = self.links[id], link.isReady else { return once.give(.failure(Self.dropped)) }
            guard let characteristic = link.characteristics[uuid] else { return once.give(.failure("It has no characteristic \(name).")) }
            link.reads[uuid] = (link.reads[uuid] ?? []).filter { !$0.isDone } + [once]
            link.peripheral.readValue(for: characteristic)
        }
    }

    private func write(_ write: BluetoothAsk.Write, to id: UUID) async -> Outcome {
        let outcome = await confirm(write, to: id)
        if case .value = outcome { return .value(write.bytes) }
        return outcome
    }

    private func confirm(_ write: BluetoothAsk.Write, to id: UUID) async -> Outcome {
        await wait(Self.valueLimit, late: .failure(Self.noValue)) { once in
            let uuid = CBUUID(string: write.characteristic)
            guard let link = self.links[id], link.isReady else { return once.give(.failure(Self.dropped)) }
            guard let characteristic = link.characteristics[uuid] else { return once.give(.failure("It has no characteristic \(write.characteristic).")) }
            guard characteristic.properties.contains(.write) else {
                guard characteristic.properties.contains(.writeWithoutResponse) else { return once.give(.failure("It takes no write to \(write.characteristic).")) }
                link.peripheral.writeValue(write.bytes, for: characteristic, type: .withoutResponse)
                return once.give(.value(write.bytes))
            }
            link.writes[uuid] = (link.writes[uuid] ?? []).filter { !$0.isDone } + [once]
            link.peripheral.writeValue(write.bytes, for: characteristic, type: .withResponse)
        }
    }

    private func devices(advertising services: [String], for seconds: TimeInterval) async -> [BluetoothDevice] {
        await wait(seconds + Self.stateLimit, late: []) { once in
            let wanted = services.map { CBUUID(string: $0) }
            self.found = [:]
            self.scanned = wanted.isEmpty ? nil : wanted
            if !wanted.isEmpty {
                for peripheral in self.central?.retrieveConnectedPeripherals(withServices: wanted) ?? [] {
                    self.found?[peripheral.identifier] = BluetoothDevice(id: peripheral.identifier.uuidString, name: peripheral.name, signal: nil)
                }
            }
            self.scan()
            self.queue.asyncAfter(deadline: .now() + seconds) {
                let devices = (self.found ?? [:]).values.sorted { ($0.signal ?? Int.min, $1.id) > ($1.signal ?? Int.min, $0.id) }
                self.found = nil
                self.scanned = nil
                self.scan()
                once.give(devices)
            }
        }
    }

    private func scan() {
        guard let central, central.state == .poweredOn else { return }
        guard found != nil || !seeks.isEmpty else { return central.stopScan() }
        central.scanForPeripherals(withServices: seeks.isEmpty ? scanned : nil)
    }

    private func drop(_ id: UUID) async {
        await wait(Self.stateLimit, late: ()) { once in
            if let link = self.links.removeValue(forKey: id) {
                link.fail(Self.dropped)
                link.ready.forEach { $0.give(false) }
                self.central?.cancelPeripheralConnection(link.peripheral)
            }
            if self.seeks.removeValue(forKey: id) != nil { self.scan() }
            once.give(())
        }
    }

    private func wait<Value: Sendable>(_ limit: TimeInterval, late: Value, _ start: @escaping @Sendable (Once<Value>) -> Void) async -> Value {
        await withCheckedContinuation { continuation in
            queue.async {
                let once = Once(continuation)
                start(once)
                self.queue.asyncAfter(deadline: .now() + limit) { once.give(late) }
            }
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state != .poweredOn {
            for link in links.values {
                link.fail(Self.dropped)
                link.ready.forEach { $0.give(false) }
            }
            links = [:]
        }
        guard central.state != .unknown, central.state != .resetting else { return }
        states.forEach { $0.give(central.state) }
        states = []
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let id = peripheral.identifier
        if found != nil {
            let name = peripheral.name ?? advertisementData[CBAdvertisementDataLocalNameKey] as? String
            let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
            if scanned.map({ wanted in services.contains(where: wanted.contains) }) ?? true {
                found?[id] = BluetoothDevice(id: id.uuidString, name: name ?? found?[id]?.name, signal: RSSI.intValue)
            }
        }
        guard let waiting = seeks.removeValue(forKey: id) else { return }
        link(peripheral, for: waiting.filter { !$0.isDone })
        scan()
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard let link = links[peripheral.identifier], link.ready.contains(where: { !$0.isDone }) else { return }
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard let link = links[peripheral.identifier] else { return }
        link.fail(Self.dropped)
        if link.ready.contains(where: { !$0.isDone }) {
            central.connect(peripheral)
        } else {
            links[peripheral.identifier] = nil
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let link = links[peripheral.identifier] else { return }
        let services = peripheral.services ?? []
        link.servicesLeft = services.count
        guard !services.isEmpty else { return ready(link) }
        services.forEach { peripheral.discoverCharacteristics(nil, for: $0) }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard let link = links[peripheral.identifier] else { return }
        for characteristic in service.characteristics ?? [] { link.characteristics[characteristic.uuid] = characteristic }
        link.servicesLeft -= 1
        if link.servicesLeft <= 0 { ready(link) }
    }

    private func ready(_ link: Link) {
        link.isReady = true
        link.ready.forEach { $0.give(true) }
        link.ready = []
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let link = links[peripheral.identifier] else { return }
        let outcome: Outcome = error.map { .failure($0.localizedDescription) } ?? .value(characteristic.value ?? Data())
        (link.reads.removeValue(forKey: characteristic.uuid) ?? []).forEach { $0.give(outcome) }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let link = links[peripheral.identifier] else { return }
        let waiting = link.writes.removeValue(forKey: characteristic.uuid) ?? []
        guard let first = waiting.first(where: { !$0.isDone }) else { return }
        first.give(error.map { .failure($0.localizedDescription) } ?? .value(characteristic.value ?? Data()))
        let rest = waiting.filter { !$0.isDone }
        if !rest.isEmpty { link.writes[characteristic.uuid] = rest }
    }
}

private final class Once<Value: Sendable>: @unchecked Sendable {
    private var continuation: CheckedContinuation<Value, Never>?

    init(_ continuation: CheckedContinuation<Value, Never>) {
        self.continuation = continuation
    }

    var isDone: Bool {
        continuation == nil
    }

    func give(_ value: Value) {
        continuation?.resume(returning: value)
        continuation = nil
    }
}
