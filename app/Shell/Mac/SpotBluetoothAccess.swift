import CoreBluetooth
import Foundation
import OpenspotCore

enum SpotBluetoothAccess {
    static let name = "bluetooth-access"
    private static let readLimit: TimeInterval = 5

    static var access: KeptAccess {
        KeptAccess(
            kept: { kept },
            fresh: { await fresh() },
            renew: { await SpotBluetoothStart().finish() },
            request: { _ = try? await SpotBluetooth().answer(.devices(seconds: 1)) },
            openSettings: { await SpotAccesses.open(.bluetooth) }
        )
    }

    static func print() -> Never {
        FileHandle.standardOutput.write(Data(kept.rawValue.utf8))
        exit(0)
    }

    private static var kept: AccessStatus {
        switch CBCentralManager.authorization {
        case .allowedAlways: .allowed
        case .notDetermined: .unasked
        default: .denied
        }
    }

    private static func fresh() async -> AccessStatus {
        guard let program = Bundle.main.executableURL,
              let word = try? await ScriptProcess.output(url: program, arguments: ["helper", name], limit: readLimit) else { return .unknown }
        return AccessStatus(rawValue: word.trimmingCharacters(in: .whitespacesAndNewlines)) ?? .unknown
    }
}
