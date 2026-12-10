import AppKit
import AVFoundation
import OpenspotCore
import ScreenCaptureKit

struct SpotScreen: MacScreen {
    static let screenRecording = "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"

    func devices() async -> [ScreenDevice] {
        var devices = await Self.displays()
        for window in SpotScreenTarget.windows() {
            let owner = window[kCGWindowOwnerName as String] as? String ?? ""
            let title = (window[kCGWindowName as String] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? owner
            let id = window[kCGWindowNumber as String] as? UInt32 ?? 0
            let app = (window[kCGWindowOwnerPID as String] as? pid_t).flatMap { NSRunningApplication(processIdentifier: $0)?.bundleURL?.path }
            devices.append(ScreenDevice(kind: .window, id: String(id), name: title, detail: owner, app: app))
        }
        let microphones = AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone], mediaType: .audio, position: .unspecified).devices
        devices += microphones.map { ScreenDevice(kind: .mic, id: $0.uniqueID, name: $0.localizedName) }
        let cameras = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera], mediaType: .video, position: .unspecified).devices
        return devices + cameras.map { ScreenDevice(kind: .camera, id: $0.uniqueID, name: $0.localizedName) }
    }

    @MainActor
    private static func displays() -> [ScreenDevice] {
        NSScreen.screens.compactMap { screen in
            guard let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { return nil }
            return ScreenDevice(kind: .display, id: String(id), name: screen.localizedName, detail: "\(Int(screen.frame.width))×\(Int(screen.frame.height))")
        }
    }

    func shot(_ capture: ScreenCapture, in folder: URL) async throws -> URL? {
        guard let found = try await SpotScreenTarget.target(of: capture.source), !Task.isCancelled else { return nil }
        let format = try capture.pictureFormat()
        let file = try CaptureFile(path: capture.file, kind: .picture, folder: Self.screenshots, current: folder, pathExtension: format.pathExtension).url
        try Self.write(try await Self.picture(of: found, cursor: capture.cursor), as: format, to: file)
        return file
    }

    func picture(of capture: ScreenCapture) async throws -> ScreenPicture? {
        guard let found = try await SpotScreenTarget.target(of: capture.source), !Task.isCancelled else { return nil }
        return try await Self.picture(of: found, cursor: capture.cursor)
    }

    func startRecording(_ capture: ScreenCapture, in folder: URL, stream: FileHandle?) async throws {
        try await SpotRecording.start(capture, in: folder, stream: stream)
    }

    func stopRecording() async throws -> ScreenRecording {
        try await SpotBlocking.run { try SpotRecording.stop() }
    }

    func recording() async throws -> ScreenRecording? {
        try await SpotBlocking.run { try SpotRecording.status() }
    }

    private static func picture(of found: ScreenTarget, cursor: Bool) async throws -> ScreenPicture {
        let target = try await SpotScreenTarget.find(found)
        let image = try await allowed { try await SCScreenshotManager.captureImage(contentFilter: target.filter, configuration: target.configuration(cursor: cursor)) }
        return ScreenPicture(image: image, scale: target.scale)
    }

    static func allowed<Value>(isolation: isolated (any Actor)? = #isolation, _ work: () async throws -> Value) async throws -> Value {
        do {
            return try await work()
        } catch {
            guard !CGPreflightScreenCaptureAccess() else { throw error }
            CGRequestScreenCaptureAccess()
            throw SpotError.failed(1, "Openspot cannot see the screen. Allow Openspot in Screen Recording, then try again.", fix: URL(string: screenRecording)!)
        }
    }

    static var screenshots: URL {
        let desktop = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true)
        guard let location = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") else { return desktop }
        let folder = URL(fileURLWithPath: (location as NSString).expandingTildeInPath, isDirectory: true)
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder) && isFolder.boolValue ? folder : desktop
    }

    private static func write(_ picture: ScreenPicture, as format: PictureFormat, to url: URL) throws {
        let folder = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let data = format.data(of: picture), (try? data.write(to: url, options: .atomic)) != nil else {
            throw SpotError.fault("Openspot cannot write to \(folder.path). Name a file in a folder that you can write to.")
        }
    }
}
