import Foundation

public enum ChopLayer: String, CaseIterable, Sendable {
    case shape, body, relief, finish

    static let shapeName = "shape.svg"
    static let normalName = "normal.png"
    static let heightName = "relief.png"
    static let reliefShapeName = "relief.svg"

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
        if let file = chop.files[self] { return URL(fileURLWithPath: file.path).lastPathComponent }
        return switch self {
        case .shape: "A scalloped circle. Takes an .svg file."
        case .body: "The foil of your key. Takes a picture."
        case .relief: chop.symbol.isEmpty ? "None. Takes a picture or an .svg file." : "A symbol. Takes a picture or an .svg file."
        case .finish: "Shows everywhere. Takes a picture, white where it shows."
        }
    }

    var names: [String] {
        switch self {
        case .shape: [Self.shapeName]
        case .body: ["body.png"]
        case .relief: [Self.normalName, Self.heightName, Self.reliefShapeName]
        case .finish: ["finish.png"]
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
