import Foundation

public enum ChopLayer: String, CaseIterable, Sendable {
    case shape, body, relief, finish

    public var title: String {
        rawValue.capitalized
    }

    public var takesShapes: Bool {
        self == .shape || self == .relief
    }

    public var takesPictures: Bool {
        self != .shape
    }

    public func line(of chop: Chop) -> String {
        if let file = chop.file(of: self) { return URL(fileURLWithPath: file).lastPathComponent }
        return switch self {
        case .shape: "A scalloped circle. Takes an .svg file."
        case .body: "The foil of your key. Takes a picture."
        case .relief: chop.symbol.isEmpty ? "None. Takes a picture or an .svg file." : "A symbol. Takes a picture or an .svg file."
        case .finish: "Shows everywhere. Takes a picture, white where it shows."
        }
    }

    var names: [String] {
        switch self {
        case .shape: [ChopFolder.shapeName]
        case .body: [ChopFolder.bodyName]
        case .relief: ChopFolder.artNames
        case .finish: [ChopFolder.maskName]
        }
    }

    var largeRefusal: SpotError {
        .fault("The \(rawValue) takes an `.svg` file of \(Self.limit / 1000) KB or less.")
    }

    var refusal: SpotError {
        switch self {
        case .shape: .fault("The shape takes an `.svg` file.")
        case .relief: .fault("The relief takes a picture or an `.svg` file.")
        case .body, .finish: .fault("The \(rawValue) takes a picture.")
        }
    }
}
