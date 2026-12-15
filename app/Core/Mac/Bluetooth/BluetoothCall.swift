import Foundation

enum BluetoothCall: NounCall {
    case devices(services: [String], seconds: String?, PrintForm)
    case read(devices: String, characteristics: [String], PrintForm)
    case write(devices: String, writes: [String], PrintForm)

    private static let read = "read a Bluetooth device"

    static let noun = CommandNoun("bluetooth", guide: "bluetooth", verbs: [
        CommandVerb(
            "devices", "[--service uuid]... [--for seconds] [--json]",
            rule: CallRule(use: .bluetooth, used: read, flags: .needsApp, needs: [.bluetooth])
        ) { words in
            guard let fit = words.fit, fit.rest.isEmpty else { return nil }
            return Self.devices(services: fit.values("--service"), seconds: fit.value("--for"), fit.form)
        },
        CommandVerb(
            "read", "[--json] <devices> <characteristic>...",
            rule: CallRule(use: .bluetooth, used: read, flags: .needsApp, needs: [.bluetooth])
        ) { words in
            guard let fit = words.fit, let first = fit.rest.first, fit.rest.count > 1 else { return nil }
            return Self.read(devices: first, characteristics: Array(fit.rest.dropFirst()), fit.form)
        },
        CommandVerb(
            "write", "[--json] <devices> <characteristic>=<hex>...",
            rule: CallRule(use: .bluetooth, used: "wrote to a Bluetooth device", inShow: .changes("changes a Bluetooth device"), flags: .needsApp, needs: [.bluetooth])
        ) { words in
            guard let fit = words.fit, let first = fit.rest.first, fit.rest.count > 1 else { return nil }
            return Self.write(devices: first, writes: Array(fit.rest.dropFirst()), fit.form)
        }
    ])
}
