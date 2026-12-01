import Foundation
@testable import OpenspotCore

struct DemoAccount {
    static let alice = DemoAccount(handle: "alice", phrase: "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about", symbol: "leaf", finish: "foil")
    static let bob = DemoAccount(handle: "bob", phrase: "legal winner thank year wave sausage worth useful legal winner thank yellow", symbol: "flame", finish: "sheen")
    static let carol = DemoAccount(handle: "carol", phrase: "letter advice cage absurd amount doctor acoustic avoid letter advice cage above", symbol: "star", finish: "none")
    static let dave = DemoAccount(handle: "dave", phrase: "zoo zoo zoo zoo zoo zoo zoo zoo zoo zoo zoo wrong", symbol: "bolt", finish: "foil")
    static let all = [alice, bob, carol, dave]

    let handle: String
    let phrase: String
    let symbol: String
    let finish: String

    var words: [String] {
        phrase.split(separator: " ").map(String.init)
    }

    var chopText: String {
        "symbol = \"\(symbol)\"\nfinish = \"\(finish)\"\n"
    }

    func key(_ index: Int = 0) throws -> AccountKey {
        try AccountKey(words: words, index: index)
    }

    func chain(through index: Int = 0) throws -> AccountChain {
        try AccountChain.derive(from: words, through: index)
    }

    func chop(in folder: URL) throws -> (hash: String, blobs: [Data]) {
        let place = folder.appendingPathComponent(handle, isDirectory: true)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try Data(chopText.utf8).write(to: place.appendingPathComponent(ChopFolder.settingsName))
        guard let read = ChopFiles.read(ChopFolder(url: place)) else { throw SpotError.fault("The chop of \(handle) does not read.") }
        return (read.hash, read.blobs)
    }
}
