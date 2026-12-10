import Foundation

extension ScreenCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let (mac, folder) = (context.mac.screen, context.folder)
        return switch self {
        case .sources:
            CommandAnswer.work { ScreenDevice.rows(of: try await Mac.part(mac, "screen").devices()) }
        case .shot(let capture):
            Self.refusal(of: capture, in: context) ?? (capture.isPiped ? Self.piped(capture, in: context) : CommandAnswer.work {
                _ = try capture.pictureFormat()
                return try await Mac.part(mac, "screen").shot(capture, in: folder).map { $0.path + "\n" } ?? ""
            })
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

    private static func piped(_ capture: ScreenCapture, in context: CallContext) -> CommandAPI.Work {
        guard !context.output.isTerminal else { return { CommandAnswer(failure: TerminalRefusal(kind: .picture).error) } }
        return CommandAnswer.work { [mac = context.mac.screen, output = context.output] in
            guard let picture = try await Mac.part(mac, "screen").picture(of: capture) else { return "" }
            guard let data = try capture.pictureFormat().data(of: picture) else { throw SpotError.fault("Openspot cannot write the picture. Try again.") }
            output.write(data)
            return ""
        }
    }

    private static func refusal(of capture: ScreenCapture, in context: CallContext) -> CommandAPI.Work? {
        guard let fence = context.readFence() else { return nil }
        let own = ProcessInfo.processInfo.environment
        let data = fence.caller.dataName.map { ScriptProcess.dataFolder(base: own, dataName: $0).path }
        for path in [capture.isPiped ? nil : capture.file, capture.events].compactMap({ $0 }) {
            let file = path.hasPrefix("/") ? URL(fileURLWithPath: path) : context.folder.appendingPathComponent(path)
            let climbs = path.split(separator: "/").contains("..")
            guard climbs || !fence.sandbox.allows(writing: file, data: data, temp: own["TMPDIR"] ?? NSTemporaryDirectory(), home: own["HOME"] ?? NSHomeDirectory()) else { continue }
            let line = "Openspot keeps \(fence.caller.name) from writing \(file.path). Name a file in its data folder or a temp folder, or add its folder to `files` in its spot.toml.\n"
            return { CommandAnswer(errors: line, code: 1) }
        }
        return nil
    }
}
