import Foundation
@testable import OpenspotCore

struct SigningDemo {
    struct Outcome: Equatable {
        let passes: Bool
        let words: [String]
    }

    static let outcomes: [String: Outcome] = [
        "Alice Versions 1-2.spot": Outcome(passes: true, words: ["Signed by @alice", "Version 2 of cups0demo"]),
        "Bob's Fork.spot": Outcome(passes: true, words: ["Signed by @bob", "Version 3 of cups0demo", "Forked from @alice", "Version 2"]),
        "Alice Signs Bob's Change.spot": Outcome(passes: true, words: ["Signed by @alice", "Version 4 of cups0demo"]),
        "Dave Replaced His Key.spot": Outcome(passes: true, words: ["Signed by @dave", "Version 2 of teas0demo"]),
        "Old Key Nothing Vouches For.spot": Outcome(passes: false, words: ["A release is signed by a key that its account replaced, and nothing that the account signed later vouches for it."]),
        "Changed After Signing.spot": Outcome(passes: false, words: ["cups.sh changed after the spot was signed."]),
        "Three Authors.spot": Outcome(passes: true, words: ["Signed by @carol", "Version 5 of cups0demo", "Forked from @alice", "Version 4"]),
        "Twelve Runs.spot": Outcome(passes: true, words: ["Signed by @bob", "Version 13 of cups0demo", "Forked from @alice"])
    ]

    private static let start = Date(timeIntervalSince1970: 1_793_000_000)
    private let work: URL
    private var blobs: [String: Data] = [:]

    init(work: URL) {
        self.work = work
    }

    mutating func write(to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let cups1 = try spot("cups", id: "cups0demo", "Cups, version 1")
        let cups2 = try spot("cups", id: "cups0demo", "Cups, version 2")
        let bobs = try spot("cups", id: "cups0demo", "Cups, as Bob pours them")
        let carols = try spot("cups", id: "cups0demo", "Cups, as Carol pours them")
        let one = try sign(cups1, over: nil, as: .alice, day: 0)
        let two = try sign(cups2, over: one, as: .alice, day: 1)
        let fork = try sign(bobs, over: two, as: .bob, day: 2)
        let contribution = try sign(bobs, over: fork, as: .alice, day: 3)
        let three = try sign(carols, over: contribution, as: .carol, day: 4)
        try zip(cups2, two, to: folder, "Alice Versions 1-2.spot")
        try zip(bobs, fork, to: folder, "Bob's Fork.spot")
        try zip(bobs, contribution, to: folder, "Alice Signs Bob's Change.spot")
        try zip(carols, three, to: folder, "Three Authors.spot")
        var turns = three
        for (index, account) in [DemoAccount.alice, .bob, .carol, .alice, .bob, .alice, .carol, .bob].enumerated() {
            turns = try sign(index.isMultiple(of: 2) ? bobs : carols, over: turns, as: account, day: 5 + Double(index))
        }
        try zip(carols, turns, to: folder, "Twelve Runs.spot")
        let changed = try SpotPackage(naming: cups2.files.map { file in
            file.path.hasSuffix(".sh") ? .init(path: file.path, isExecutable: true, contents: Data("#!/bin/sh\necho 'title=Cups, changed after signing'\n".utf8)) : file
        })
        try zip(changed, two, to: folder, "Changed After Signing.spot")
        let teas1 = try spot("teas", id: "teas0demo", "Teas, signed by the first key")
        let teas2 = try spot("teas", id: "teas0demo", "Teas, signed by the second key")
        let teas3 = try spot("teas", id: "teas0demo", "Teas, signed by the first key again")
        let before = try sign(teas1, over: nil, as: .dave, day: 0)
        let after = try sign(teas2, over: before, as: .dave, key: 1, day: 1)
        try zip(teas2, after, to: folder, "Dave Replaced His Key.spot")
        let stolen = try Release.sign(
            teas3.releaseFiles, spot: "teas0demo", version: 3, account: after.owner.id, handle: DemoAccount.dave.handle, parent: after.last.id, readme: "",
            by: DemoAccount.dave.key(0), at: Self.start + 2 * 86_400
        )
        try zip(teas3, after, to: folder, "Old Key Nothing Vouches For.spot", proof: after.text + stolen.event.line + "\n")
    }

    private mutating func spot(_ name: String, id: String, _ title: String) throws -> SpotPackage {
        let files: [SpotPackage.File] = [
            .init(path: "\(name).spot/spot.toml", isExecutable: false, contents: Data("id = \"\(id)\"\ntitle = \"\(name.capitalized)\"\nicon = \"cup.and.saucer\"\n".utf8)),
            .init(path: "\(name).spot/\(name).sh", isExecutable: true, contents: Data("#!/bin/sh\necho 'title=\(title)'\n".utf8)),
            .init(path: "\(name).spot/readme.md", isExecutable: false, contents: Data("\(title).\n".utf8))
        ]
        for file in files { blobs[FileHash.name(of: file.contents)] = file.contents }
        return try SpotPackage(naming: files)
    }

    private mutating func sign(_ spot: SpotPackage, over base: SpotProof?, as account: DemoAccount, key index: Int = 0, day: Double) throws -> SpotProof {
        let chop = try account.chop(in: work.appendingPathComponent("chops", isDirectory: true))
        for data in chop.blobs { blobs[FileHash.name(of: data)] = data }
        guard let id = spot.roots.first.flatMap({ spot.text(of: Manifest.fileName, in: $0) }).flatMap({ Manifest(text: $0, folder: "").id }) else {
            throw SpotError.fault("A demo spot names no id.")
        }
        return try spot.signed(
            spot: id, over: base, by: account.chain(through: index), key: account.key(index), handle: account.handle, chop: chop.hash,
            at: Self.start + day * 86_400
        )
    }

    private func zip(_ spot: SpotPackage, _ proof: SpotProof, to folder: URL, _ name: String, proof text: String? = nil) throws {
        let file = folder.appendingPathComponent(name)
        let proven = spot.proving(proof) { blobs[$0] }
        guard let text else { return try proven.zip(to: file) }
        let place = work.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try proven.write(to: place)
        let root = place.appendingPathComponent(spot.roots.first ?? "", isDirectory: true)
        try Data(text.utf8).write(to: root.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.fileName))
        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-c", "-k", "--sequesterRsrc", root.path, file.path]
        try ditto.run()
        ditto.waitUntilExit()
        guard ditto.terminationStatus == 0 else { throw SpotError.fault("ditto did not zip \(name).") }
    }
}
