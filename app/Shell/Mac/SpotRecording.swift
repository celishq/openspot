import AppKit
import AVFoundation
import OpenspotCore

@MainActor
enum SpotRecording {
    nonisolated static let capability = Capability(name: "screen")
    nonisolated private static let microphonePane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
    nonisolated private static let cameraPane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera"
    private static var session: SpotRecordingSession?
    private static var ended: ScreenRecording?
    private static var termination: (any DispatchSourceSignal)?

    private static var isBusy: Bool {
        session != nil || ended != nil
    }

    nonisolated static func start(_ capture: ScreenCapture, in folder: URL, stream: FileHandle?) async throws {
        guard let target = try await SpotScreenTarget.target(of: capture.source) else { return }
        let file = stream != nil ? URL(fileURLWithPath: ScreenRecording.stream) : try CaptureFile(path: capture.file, kind: .video, folder: SpotScreen.screenshots, current: folder).url
        var camera: String?
        for input in capture.inputs {
            switch input {
            case .system: break
            case .mic: try await allow(.audio, "Openspot cannot hear the microphone. Allow Openspot in Microphone, then try again.", microphonePane)
            case .camera:
                try await allow(.video, "Openspot cannot see the camera. Allow Openspot in Camera, then try again.", cameraPane)
                camera = CaptureFile.camera(beside: file).path
            }
        }
        let events = capture.events.map { $0.hasPrefix("/") ? $0 : folder.appendingPathComponent($0).path }
        guard !Task.isCancelled else { return }
        let plan = RecordingRequest.Plan(target: target, inputs: capture.inputs, cursor: capture.cursor, file: stream != nil ? ScreenRecording.stream : file.path, camera: camera, events: events)
        let started = try await SpotBlocking.run { try ask(.start(plan), handing: stream) }
        if let group = started.value("group").flatMap(pid_t.init) { Lifeline.shared.keep(group) }
    }

    nonisolated static func stop() throws -> ScreenRecording {
        guard let recording = ScreenRecording(block: try ask(.stop)) else {
            throw SpotError.fault("The recording helper cannot read this call. Run the command again.")
        }
        return recording
    }

    nonisolated static func status() throws -> ScreenRecording? {
        ScreenRecording(block: try ask(.status))
    }

    static func serve() -> Never {
        let app = NSApplication.shared
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { Task { await SpotRecording.end() } }
        source.resume()
        termination = source
        capability.serve(isBusy: { await SpotRecording.isBusy }, runMain: { MainActor.assumeIsolated { app.run() }; exit(0) }, handed: { request, handed in
            await SpotRecording.answer(to: String(decoding: request, as: UTF8.self), handed: handed)
        })
    }

    private static func end() async {
        if let running = session {
            session = nil
            _ = await running.stop()
        }
        exit(0)
    }

    nonisolated private static func ask(_ request: RecordingRequest, handing stream: FileHandle? = nil) throws -> TextBlock {
        let answer = String(decoding: try capability.call(Data(request.text.utf8), handing: stream), as: UTF8.self)
        let block = TextBlock.blocks(in: answer).first ?? TextBlock(fields: [])
        guard let fault = block.value("fault") else { return block }
        if let link = block.value("link").flatMap(URL.init(string:)) { throw SpotError.failed(1, fault, fix: link) }
        throw SpotError.fault(fault)
    }

    nonisolated private static func allow(_ media: AVMediaType, _ fault: String, _ pane: String) async throws {
        guard AVCaptureDevice.authorizationStatus(for: media) != .authorized else { return }
        guard await AVCaptureDevice.requestAccess(for: media) else { throw SpotError.failed(1, fault, fix: URL(string: pane)!) }
    }

    private static func answer(to text: String, handed: FileHandle?) async -> Data {
        let block: TextBlock
        do {
            block = try await respond(to: RecordingRequest(text: text), handed: handed)
        } catch let SpotError.failed(_, fault, fix: link?) {
            block = TextBlock(fields: [.init(key: "fault", value: fault), .init(key: "link", value: link.absoluteString)])
        } catch {
            block = TextBlock(fields: [.init(key: "fault", value: (error as? SpotError)?.reason ?? error.localizedDescription)])
        }
        return Data(block.text.utf8)
    }

    private static func respond(to request: RecordingRequest?, handed: FileHandle?) async throws -> TextBlock {
        switch request {
        case .start(let plan)?:
            if let session {
                let file = session.status.file
                let name = file == ScreenRecording.stream ? "stdout" : URL(fileURLWithPath: file).lastPathComponent
                throw SpotError.fault("Openspot is already recording to \(name). Run `openspot screen record stop` first.")
            }
            let isStream = plan.file == ScreenRecording.stream
            guard !isStream || handed != nil else { throw SpotError.fault("The recording helper got no stdout to stream to. Run the command again.") }
            ended = nil
            session = try await SpotRecordingSession.start(plan, to: isStream ? handed : nil) { stopped, recording in
                guard session === stopped else { return }
                session = nil
                ended = recording
            }
            let group = isStream && getpgrp() == getpid() ? TextBlock.Field(key: "group", value: String(getpid())) : nil
            return TextBlock(fields: [.init(key: "state", value: ScreenRecording.State.recording.rawValue)] + [group].compactMap { $0 })
        case .stop?:
            if let running = session {
                session = nil
                return await running.stop().block
            }
            guard let last = ended else {
                throw SpotError.fault("Openspot is not recording. Start a recording with `openspot screen record start`.")
            }
            ended = nil
            return last.block
        case .status?:
            return session?.status.block ?? ended?.block ?? TextBlock(fields: [.init(key: "state", value: ScreenRecording.State.idle.rawValue)])
        case nil:
            throw SpotError.fault("The recording helper cannot read this call. Run the command again.")
        }
    }
}
