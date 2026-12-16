import Foundation

public struct Chop: Hashable, Sendable {
    public enum Relief: String, CaseIterable, Sendable {
        case flat, raised, pressed
    }

    public enum Finish: String, CaseIterable, Sendable {
        case foil, sheen, none
    }

    public static let depths = 0...3.0
    public static let shines = 0...1.0
    public static let plainSymbol = "signature"
    public static let plain = Chop()

    public let files: [ChopLayer: ChopFile]
    public let symbol: String
    public let relief: Relief
    public let depth: Double
    public let finish: Finish
    public let shine: Double

    init(files: [ChopLayer: ChopFile] = [:], symbol: String = plainSymbol, relief: Relief = .raised, depth: Double = 1, finish: Finish = .foil, shine: Double = 1) {
        self.files = files
        self.symbol = symbol
        self.relief = relief
        self.depth = min(max(depth, Self.depths.lowerBound), Self.depths.upperBound)
        self.finish = finish
        self.shine = min(max(shine, Self.shines.lowerBound), Self.shines.upperBound)
    }

    public func with(relief: Relief? = nil, depth: Double? = nil, finish: Finish? = nil, shine: Double? = nil) -> Chop {
        Chop(files: files, symbol: symbol, relief: relief ?? self.relief, depth: depth ?? self.depth, finish: finish ?? self.finish, shine: shine ?? self.shine)
    }

    public var hasFoil: Bool {
        finish != .none
    }

    public var hasFoilColor: Bool {
        finish == .foil
    }

    public var reliefIsShape: Bool {
        files[.relief].map { $0.path.hasSuffix(".svg") } ?? !symbol.isEmpty
    }

    public var reliefIsNormal: Bool {
        files[.relief].map { URL(fileURLWithPath: $0.path).lastPathComponent == ChopLayer.normalName } == true
    }

    public var signedDepth: Double {
        switch relief {
        case .flat: 0
        case .raised: depth
        case .pressed: -depth
        }
    }
}
