import XCTest
@testable import OpenspotCore

final class KnownChainsTests: XCTestCase {
    private let dave = DemoAccount.dave

    private func teas(_ title: String) throws -> SpotPackage {
        try SpotPackage(naming: [.init(path: "teas.spot/teas.sh", isExecutable: true, contents: Data("#!/bin/sh\necho 'title=\(title)'\n".utf8))])
    }

    private func signed(_ spot: SpotPackage, over base: SpotProof? = nil, by chain: AccountChain, key index: Int) throws -> SpotPackage {
        spot.proving(try spot.signed(spot: "teas0", over: base, by: chain, key: dave.key(index), handle: dave.handle))
    }

    private func rotated(vouching releases: [String]) throws -> AccountChain {
        try dave.chain().rotated(to: dave.key(1), vouching: releases)
    }

    func testAnUpdateByAStolenOldKeyWithAShortChainIsRefusedOnceTheMacKnowsTheLongerChain() throws {
        let root = try temporaryFolder()
        let spots = root.appendingPathComponent("spots", isDirectory: true)
        let first = try signed(teas("Teas 1"), by: dave.chain(), key: 0)
        let firstProof = try XCTUnwrap(first.proof)
        let replaced = try rotated(vouching: [firstProof.last.id])
        try first.proving(SpotProof(accounts: [replaced], releases: firstProof.releases)).write(to: spots)
        let stolen = try signed(teas("Teas, stolen"), over: firstProof, by: dave.chain(), key: 0)
        let chains = KnownChains(url: root, spots: spots)

        XCTAssertNoThrow(try stolen.checkedProof())
        XCTAssertThrowsError(try ReviewSpot(spot: stolen, folder: spots, chains: chains)) {
            XCTAssertEqual(($0 as? SpotError)?.reason, "A release is signed by a key that its account replaced, and nothing that the account signed later vouches for it.")
        }
        XCTAssertEqual(chains.read(replaced.id), replaced)
    }

    func testAnOldReleaseThatTheReplacementVouchesForPassesWithTheReleasesBeforeIt() throws {
        let root = try temporaryFolder()
        let first = try signed(teas("Teas 1"), by: dave.chain(), key: 0)
        let second = try signed(teas("Teas 2"), over: first.proof, by: dave.chain(), key: 0)
        let chains = KnownChains(url: root, spots: nil)
        try chains.keep(rotated(vouching: [try XCTUnwrap(second.proof).last.id]))

        XCTAssertEqual(try second.checkedProof(by: chains).owner.keys.count, 2)
        XCTAssertThrowsError(try first.checkedProof(by: chains))
    }

    func testAnOldKeyReleaseMadeAfterTheReplacementIsVouchedForByNothingAndFails() throws {
        let root = try temporaryFolder()
        let first = try signed(teas("Teas 1"), by: dave.chain(), key: 0)
        let replaced = try rotated(vouching: [try XCTUnwrap(first.proof).last.id])
        let late = try signed(teas("Teas, late"), over: first.proof, by: dave.chain(), key: 0)
        let chains = KnownChains(url: root, spots: nil)
        try chains.keep(replaced)

        XCTAssertThrowsError(try late.checkedProof(by: chains))
        XCTAssertNoThrow(try signed(teas("Teas 2"), over: XCTUnwrap(first.checkedProof(by: chains)), by: replaced, key: 1).checkedProof(by: chains))
    }

    func testTwoRivalChainsKeepTheFirstThatThisMacSaw() throws {
        let chains = KnownChains(url: try temporaryFolder(), spots: nil)
        let one = try rotated(vouching: ["a"])
        let other = try rotated(vouching: ["b"])

        XCTAssertEqual(try chains.newest(try dave.chain()), try dave.chain())
        XCTAssertEqual(try chains.newest(one), one)
        XCTAssertThrowsError(try chains.newest(other))
        XCTAssertEqual(try chains.newest(dave.chain()), one)
        XCTAssertEqual(chains.read(one.id), one)
    }
}
