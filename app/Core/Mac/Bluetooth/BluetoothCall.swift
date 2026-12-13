import Foundation

enum BluetoothCall: NounCall {
    case devices(services: [String], seconds: String?, PrintForm)
    case read(devices: String, characteristics: [String], PrintForm)
    case write(devices: String, writes: [String], PrintForm)

    private static let read = "read a Bluetooth device"

    static let noun = CommandNoun("bluetooth", group: .mac, guide: "bluetooth", verbs: [
        CommandVerb(
            "devices", "[--service uuid]... [--for seconds] [--json]",
            "Prints each Bluetooth LE device in reach as a row, with its id and its signal. It looks for 3 seconds, or the seconds of --for. --service keeps only the devices that advertise the service.",
            rule: CallRule(use: .bluetooth, used: read, flags: .needsApp, needs: [.bluetooth])
        ) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.devices(services: fit.values("--service"), seconds: fit.value("--for"), fit.form)
        },
        CommandVerb(
            "read", "[--json] <devices> <characteristic>...",
            "Prints the value of each characteristic of each device as hex, one block each. Devices are ids with a comma between them. A device that gives no answer gets a failure line, and the call ends with code 1.",
            rule: CallRule(use: .bluetooth, used: read, flags: .needsApp, needs: [.bluetooth])
        ) { words in
            guard let fit = words.fit, let first = fit.rest.first, fit.rest.count > 1 else { return nil }
            return Self.read(devices: first, characteristics: Array(fit.rest.dropFirst()), fit.form)
        },
        CommandVerb(
            "write", "[--json] <devices> <characteristic>=<hex>...",
            "Writes the bytes to each characteristic of each device, in order, and waits until the device confirms each. It prints one block for each write.",
            rule: CallRule(use: .bluetooth, used: "wrote to a Bluetooth device", inShow: .changes("changes a Bluetooth device"), flags: .needsApp, needs: [.bluetooth])
        ) { words in
            guard let fit = words.fit, let first = fit.rest.first, fit.rest.count > 1 else { return nil }
            return Self.write(devices: first, writes: Array(fit.rest.dropFirst()), fit.form)
        }
    ])
}
