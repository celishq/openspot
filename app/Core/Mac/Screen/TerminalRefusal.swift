import Foundation

public struct TerminalRefusal: Equatable, Sendable {
    public let kind: CaptureFile.Kind

    public init(kind: CaptureFile.Kind) {
        self.kind = kind
    }

    public var what: String {
        switch kind {
        case .picture: "Openspot cannot write a picture to the terminal."
        case .video: "Openspot cannot write a video to the terminal."
        }
    }

    public var step: String {
        "Name a file, or pipe it to a command."
    }

    public var error: SpotError {
        .fault("\(what) \(step)")
    }
}
