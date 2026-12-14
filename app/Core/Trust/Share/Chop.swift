import Foundation

public struct Chop: Equatable, Sendable {
    public enum Relief: String, CaseIterable, Sendable {
        case flat, raised, pressed
    }

    public enum Finish: String, CaseIterable, Sendable {
        case foil, sheen, none
    }

    public static let plainSymbol = "signature"
    static let deepest = 3.0
    public static let plain = Chop(shape: nil, body: nil, art: nil, symbol: plainSymbol, relief: .raised, depth: 1, finish: .foil, shine: 1, mask: nil)

    public let shape: String?
    public let body: String?
    public let art: String?
    public let symbol: String
    public let relief: Relief
    public let depth: Double
    public let finish: Finish
    public let shine: Double
    public let mask: String?

    init(shape: String?, body: String?, art: String?, symbol: String, relief: Relief, depth: Double, finish: Finish, shine: Double, mask: String?) {
        self.shape = shape
        self.body = body
        self.art = art
        self.symbol = symbol
        self.relief = relief
        self.depth = depth
        self.finish = finish
        self.shine = shine
        self.mask = mask
    }

    public init(values: [String: [String]]) {
        shape = values["shape"]?.last
        body = values["body"]?.last
        art = values["art"]?.last
        symbol = values["symbol"]?.last ?? Self.plainSymbol
        relief = values["relief"]?.last.flatMap(Relief.init(rawValue:)) ?? .raised
        depth = values["depth"]?.last.flatMap(Double.init).map { min(max($0, 0), Self.deepest) } ?? 1
        finish = values["finish"]?.last.flatMap(Finish.init(rawValue:)) ?? .foil
        shine = values["shine"]?.last.flatMap(Double.init).map { min(max($0, 0), 1) } ?? 1
        mask = values["mask"]?.last
    }

    public var hasFoil: Bool {
        finish != .none
    }

    public var hasFoilColor: Bool {
        finish == .foil
    }

    public var artIsShape: Bool {
        art.map { $0.hasSuffix(".svg") } ?? !symbol.isEmpty
    }

    public var artIsNormal: Bool {
        art.map { URL(fileURLWithPath: $0).lastPathComponent == ChopFolder.normalName } == true
    }

    public var signedDepth: Double {
        switch relief {
        case .flat: 0
        case .raised: depth
        case .pressed: -depth
        }
    }

    var fields: [(String, String)] {
        [("shape", shape), ("body", body), ("art", art), ("mask", mask), ("symbol", symbol), ("relief", relief.rawValue), ("depth", String(depth)), ("finish", finish.rawValue), ("shine", String(shine))].compactMap { key, value in value.map { (key, $0) } }
    }
}
