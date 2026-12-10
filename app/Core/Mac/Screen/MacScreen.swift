import Foundation

public protocol MacScreen: Sendable {
    func devices() async -> [ScreenDevice]
    func shot(_ capture: ScreenCapture, in folder: URL) async throws -> URL?
    func picture(of capture: ScreenCapture) async throws -> ScreenPicture?
    func startRecording(_ capture: ScreenCapture, in folder: URL, stream: FileHandle?) async throws
    func stopRecording() async throws -> ScreenRecording
    func recording() async throws -> ScreenRecording?
}
