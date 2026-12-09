import Foundation

extension ScreenCommand {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let (mac, folder) = (context.mac.screen, context.folder)
        return switch self {
        case .sources:
            CommandAnswer.work { ScreenDevice.rows(of: try await Mac.part(mac, "screen").devices()) }
        case .shot(let capture):
            Self.refusal(of: capture, in: context) ?? CommandAnswer.work { try await Mac.part(mac, "screen").shot(capture, in: folder).map { $0.path + "\n" } ?? "" }
        case .recordStart(let capture):
            Self.refusal(of: capture, in: context) ?? CommandAnswer.work {
                try await Mac.part(mac, "screen").startRecording(capture, in: folder)
                return ""
            }
        case .recordStop:
            { do { return try await Mac.part(mac, "screen").stopRecording().stopAnswer } catch { return CommandAnswer(failure: error) } }
        case .recordStatus:
            CommandAnswer.work { ScreenRecording.status(of: try await Mac.part(mac, "screen").recording()) }
        }
    }

    private static func refusal(of capture: ScreenCapture, in context: CallContext) -> CommandAPI.Work? {
        guard let fence = context.readFence() else { return nil }
        let own = ProcessInfo.processInfo.environment
        let data = fence.caller.dataName.map { ScriptProcess.dataFolder(base: own, dataName: $0).path }
        for path in [capture.file, capture.events].compactMap({ $0 }) {
            let file = path.hasPrefix("/") ? URL(fileURLWithPath: path) : context.folder.appendingPathComponent(path)
            let climbs = path.split(separator: "/").contains("..")
            guard climbs || !fence.sandbox.allows(writing: file, data: data, temp: own["TMPDIR"] ?? NSTemporaryDirectory(), home: own["HOME"] ?? NSHomeDirectory()) else { continue }
            let line = "Openspot keeps \(fence.caller.name) from writing \(file.path). Name a file in its data folder or a temp folder, or add its folder to `files` in its spot.toml.\n"
            return { CommandAnswer(errors: line, code: 1) }
        }
        return nil
    }
}
