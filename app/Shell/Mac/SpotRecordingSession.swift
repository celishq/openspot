import AVFoundation
import OpenspotCore
import ScreenCaptureKit

@MainActor
final class SpotRecordingSession {
    private let plan: RecordingRequest.Plan
    private let stream: SCStream
    private let output: SCRecordingOutput?
    private let piped: SpotRecordingStream?
    private let videoEnd: SpotFileEnd
    private let camera: (session: AVCaptureSession, movie: AVCaptureMovieFileOutput, end: SpotFileEnd)?
    private let events: SpotInputLog?
    private let started = Date()
    private var result: ScreenRecording?

    private init(plan: RecordingRequest.Plan, stream: SCStream, output: SCRecordingOutput?, piped: SpotRecordingStream?, videoEnd: SpotFileEnd, camera: (AVCaptureSession, AVCaptureMovieFileOutput, SpotFileEnd)?, events: SpotInputLog?) {
        self.plan = plan
        self.stream = stream
        self.output = output
        self.piped = piped
        self.videoEnd = videoEnd
        self.camera = camera
        self.events = events
    }

    static func start(_ plan: RecordingRequest.Plan, to piping: FileHandle?, onEnd: @escaping @MainActor (SpotRecordingSession, ScreenRecording) -> Void) async throws -> SpotRecordingSession {
        let target = try await SpotScreenTarget.find(plan.target)
        let file = URL(fileURLWithPath: plan.file)
        if piping == nil {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? FileManager.default.removeItem(at: file)
        }
        let configuration = target.configuration(cursor: plan.cursor)
        configuration.width -= configuration.width % 2
        configuration.height -= configuration.height % 2
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        for input in plan.inputs {
            switch input {
            case .system:
                configuration.capturesAudio = true
                configuration.excludesCurrentProcessAudio = true
            case .mic(let id):
                configuration.captureMicrophone = true
                configuration.microphoneCaptureDeviceID = id
            case .camera: break
            }
        }
        let camera = try plan.camera.map { try cameraParts(plan.inputs, to: $0) }
        let events = try plan.events.map { try SpotInputLog(path: $0, frame: target.frame, scale: target.scale) }
        let end = SpotFileEnd { [events] in events?.begin() }
        let quit = SpotFileEnd()
        let stream = SCStream(filter: target.filter, configuration: configuration, delegate: end)
        let piped = piping.map { SpotRecordingStream(output: $0, inputs: plan.inputs) { quit.close() } }
        let output = piped == nil ? SCRecordingOutput(configuration: recordingConfiguration(of: file, size: configuration), delegate: end) : nil
        do {
            if let output { try stream.addRecordingOutput(output) }
            if let piped { try addOutputs(of: piped, for: plan.inputs, to: stream) }
            try await SpotScreen.allowed { try await stream.startCapture() }
        } catch {
            events?.stop()
            _ = await piped?.finish()
            throw error
        }
        if piped != nil { events?.begin() }
        let session = SpotRecordingSession(plan: plan, stream: stream, output: output, piped: piped, videoEnd: end, camera: camera, events: events)
        if let camera {
            camera.0.startRunning()
            camera.1.startRecording(to: URL(fileURLWithPath: plan.camera!), recordingDelegate: camera.2)
        }
        do {
            try events?.listen()
        } catch {
            _ = await session.stop()
            throw error
        }
        session.ends(by: end, saying: "The recording ended before `openspot screen record stop`, as macOS stopped it.", onEnd: onEnd)
        if piped != nil { session.ends(by: quit, saying: nil, onEnd: onEnd) }
        return session
    }

    private func ends(by signal: SpotFileEnd, saying fault: String?, onEnd: @escaping @MainActor (SpotRecordingSession, ScreenRecording) -> Void) {
        Task { [weak self] in
            _ = try? await signal.wait()
            guard let self, result == nil else { return }
            let stopped = await stop()
            onEnd(self, ScreenRecording(
                file: stopped.file, camera: stopped.camera, events: stopped.events, seconds: stopped.seconds,
                state: .ended, fault: stopped.fault ?? fault, isLogFull: stopped.isLogFull
            ))
        }
    }

    private static func recordingConfiguration(of file: URL, size: SCStreamConfiguration) -> SCRecordingOutputConfiguration {
        let recording = SCRecordingOutputConfiguration()
        recording.outputURL = file
        recording.outputFileType = file.pathExtension.lowercased() == "mov" ? .mov : .mp4
        recording.videoCodecType = SpotRecordingStream.codec(width: size.width, height: size.height)
        return recording
    }

    private static func addOutputs(of piped: SpotRecordingStream, for inputs: [ScreenInput], to stream: SCStream) throws {
        try stream.addStreamOutput(piped, type: .screen, sampleHandlerQueue: piped.queue)
        for input in inputs {
            switch input {
            case .system: try stream.addStreamOutput(piped, type: .audio, sampleHandlerQueue: piped.queue)
            case .mic: try stream.addStreamOutput(piped, type: .microphone, sampleHandlerQueue: piped.queue)
            case .camera: break
            }
        }
    }

    var status: ScreenRecording {
        ScreenRecording(file: plan.file, camera: plan.camera, events: plan.events, seconds: Int(Date().timeIntervalSince(started)), isLogFull: events?.isFull ?? false)
    }

    func stop() async -> ScreenRecording {
        if let result { return result }
        result = status
        events?.stop()
        try? await stream.stopCapture()
        var failure: Error?
        if let piped {
            failure = await piped.finish()
        } else {
            do { try await videoEnd.wait() } catch { failure = error }
        }
        if let camera {
            camera.movie.stopRecording()
            do { try await camera.end.wait() } catch { failure = failure ?? error }
            camera.session.stopRunning()
        }
        let now = status
        let place = plan.file == ScreenRecording.stream ? "went to stdout" : "is in \(plan.file)"
        let fault = failure.map { "The recording stopped with a fault: \($0.localizedDescription) What it wrote \(place)." }
        let stopped = ScreenRecording(file: now.file, camera: now.camera, events: now.events, seconds: now.seconds, fault: fault, isLogFull: now.isLogFull)
        result = stopped
        return stopped
    }

    private static func cameraParts(_ inputs: [ScreenInput], to path: String) throws -> (AVCaptureSession, AVCaptureMovieFileOutput, SpotFileEnd) {
        let id = inputs.lazy.compactMap { input -> String?? in
            if case .camera(let id) = input { return .some(id) }
            return nil
        }.first ?? nil
        guard let device = id.flatMap(AVCaptureDevice.init(uniqueID:)) ?? (id == nil ? AVCaptureDevice.default(for: .video) : nil) else {
            throw SpotError.fault("Openspot cannot find the camera \(id ?? ""). Run `openspot screen sources` to see each camera.")
        }
        let session = AVCaptureSession()
        let movie = AVCaptureMovieFileOutput()
        let input = try AVCaptureDeviceInput(device: device)
        guard session.canAddInput(input), session.canAddOutput(movie) else {
            throw SpotError.fault("Openspot cannot record \(device.localizedName). Close the app that uses it, then try again.")
        }
        session.addInput(input)
        session.addOutput(movie)
        try? FileManager.default.removeItem(atPath: path)
        return (session, movie, SpotFileEnd())
    }
}
