import Foundation

extension ScreenCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        let (mac, folder) = (context.mac.screen, context.folder)
        return switch self {
        case .sources:
            CommandAnswer.work { ScreenDevice.rows(of: try await Mac.part(mac, "screen").devices()) }
        case .shot(let capture):
            Self.refusal(of: capture, in: context) ?? (capture.isToStdout ? Self.keepingStdout(true, Self.piped(capture, in: context)) : CommandAnswer.work {
                _ = try capture.pictureFormat()
                return try await Mac.part(mac, "screen").shot(capture, in: folder).map { $0.path + "\n" } ?? ""
            })
        case .recordStart(let capture):
            Self.refusal(of: capture, in: context) ?? Self.keepingStdout(capture.isToStdout, CommandAnswer.work { [output = context.output] in
                let stream = try Self.stream(of: capture, to: output)
                try await Mac.part(mac, "screen").startRecording(capture, in: folder, stream: stream)
                return ""
            })
        case .recordStop:
            { do { return try await Mac.part(mac, "screen").stopRecording().stopAnswer } catch { return CommandAnswer(failure: error) } }
        case .recordStatus:
            CommandAnswer.work { ScreenRecording.status(of: try await Mac.part(mac, "screen").recording()) }
        }
    }

    private static func keepingStdout(_ isToStdout: Bool, _ work: @escaping CommandAPI.Work) -> CommandAPI.Work {
        guard isToStdout else { return work }
        return {
            let answer = await work()
            guard answer.code != 0, !answer.output.isEmpty else { return answer }
            return CommandAnswer(errors: answer.errors + answer.output, code: answer.code)
        }
    }

    private static func stream(of capture: ScreenCapture, to output: CommandOutput) throws -> FileHandle? {
        guard capture.isToStdout else { return nil }
        try output.refuseBinary("a video")
        if capture.inputs.contains(where: { $0.kind == "camera" }) {
            throw SpotError.fault("Openspot cannot stream the camera. Name a .mp4 or .mov file to record it beside the video.")
        }
        guard let copy = output.handOff() else {
            throw SpotError.fault("Openspot can stream a video only to the stdout of the `openspot` command. Name a file.")
        }
        return copy
    }

    private static func piped(_ capture: ScreenCapture, in context: CallContext) -> CommandAPI.Work {
        CommandAnswer.work { [mac = context.mac.screen, output = context.output] in
            try output.refuseBinary("a picture")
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
        for path in [capture.isToStdout ? nil : capture.file, capture.events].compactMap({ $0 }) {
            let file = path.hasPrefix("/") ? URL(fileURLWithPath: path) : context.folder.appendingPathComponent(path)
            let climbs = path.split(separator: "/").contains("..")
            guard climbs || !fence.sandbox.allows(writing: file, data: data, temp: own["TMPDIR"] ?? NSTemporaryDirectory(), home: own["HOME"] ?? NSHomeDirectory()) else { continue }
            let line = "Openspot keeps \(fence.caller.name) from writing \(file.path). Name a file in its data folder or a temp folder, or add its folder to `files` in its spot.toml.\n"
            return { CommandAnswer(errors: line, code: 1) }
        }
        return nil
    }
}
