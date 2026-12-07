import XCTest
@testable import OpenspotCore

final class EmojiCatalogTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
    }

    private func write(names: [String: String], language: String = "en", order: [String]) throws {
        let place = folder.appendingPathComponent("\(language).lproj")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: names, format: .binary, options: 0)
        try data.write(to: place.appendingPathComponent("AppleName.strings"))
        try writeOrder(order)
    }

    private func writeOrder(_ order: [String]) throws {
        var meta = Data([0, 0, 1])
        for emoji in order { meta += Data(emoji.utf8) + Data([0, 2]) }
        try meta.write(to: folder.appendingPathComponent("emojimeta.dat"))
    }

    private func write(keywords: String, language: String = "en") throws {
        let place = folder.appendingPathComponent("Keywords")
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        try (Data(keywords.utf8) as NSData).compressed(using: .lzma).write(to: place.appendingPathComponent("\(language).tsv.xz"))
    }

    private func rows(tone: EmojiCatalog.Tone = .none, languages: [String] = ["en"]) throws -> [SpotItem] {
        let keywords = GlyphKeywords(folder: folder.appendingPathComponent("Keywords"), languages: languages)
        return Frame(text: try EmojiCatalog(resources: folder, languages: languages, keywords: keywords).rows(tone: tone)).items
    }

    func testRowsFollowTheOrderOfTheMac() throws {
        try write(names: ["😂": "joy", "😀": "grin"], order: ["😀", "😂"])

        XCTAssertEqual(try rows().map(\.title), ["grin", "joy"])
    }

    func testAnEmojiWithNoPlaceInTheOrderComesLast() throws {
        try write(names: ["🥰": "love", "😀": "grin"], order: ["😀"])

        XCTAssertEqual(try rows().map(\.title), ["grin", "love"])
    }

    func testARowRunsAndDrawsItsEmoji() throws {
        try write(names: ["😀": "grin"], order: ["😀"])
        let row = try XCTUnwrap(try rows().first)

        XCTAssertEqual(row.run, "😀")
        XCTAssertEqual(row.glyph, "😀")
    }

    func testAToneTakesTheFormThatTheMacHasOrStaysYellow() throws {
        let cases: [(name: String, names: [String: String], order: [String], runs: [String])] = [
            ("a form that the Mac has", ["👍": "thumbs up", "😀": "grin"], ["😀", "👍", "👍🏽"], ["😀", "👍🏽"]),
            ("both people of a pair and not their hands", ["🧑‍🤝‍🧑": "people"], ["🧑‍🤝‍🧑", "🧑🏽‍🤝‍🧑🏽"], ["🧑🏽‍🤝‍🧑🏽"]),
            ("the mark that asked for a picture dropped", ["⛹️‍♂️": "man with ball"], ["⛹️‍♂️", "⛹🏽‍♂️"], ["⛹🏽‍♂️"]),
            ("no form in that tone stays yellow", ["👨‍👩‍👧": "family"], ["👨‍👩‍👧"], ["👨‍👩‍👧"])
        ]

        for emoji in cases {
            try write(names: emoji.names, order: emoji.order)

            XCTAssertEqual(try rows(tone: .medium).map(\.run), emoji.runs, emoji.name)
        }
    }

    func testAnEmojiThatTakesAToneNamesItsFormInEachToneAndOthersNameNone() throws {
        try write(names: ["👍": "thumbs up", "😀": "grin"], order: ["😀", "👍", "👍🏻", "👍🏽", "👍🏿"])
        let blocks = { (tone: EmojiCatalog.Tone) in
            TextBlock.blocks(in: try EmojiCatalog(resources: self.folder, languages: ["en"], keywords: GlyphKeywords(folder: self.folder.appendingPathComponent("Keywords"), languages: ["en"])).rows(tone: tone))
        }

        XCTAssertNil(try blocks(.none).first?.value("tones"))
        XCTAssertEqual(try blocks(.none).last?.value("tones"), "👍 👍🏻 👍 👍🏽 👍 👍🏿")
        XCTAssertEqual(try blocks(.dark).last?.value("tones"), "👍 👍🏻 👍 👍🏽 👍 👍🏿")
    }

    func testAVariantForARegionIsLeftOut() throws {
        try write(names: ["😀": "grin", "🇹🇼@CH-SKU": "flag"], order: ["😀"])

        XCTAssertEqual(try rows().map(\.title), ["grin"])
    }

    func testNamesComeInTheFirstLanguageTheMacHas() throws {
        try write(names: ["👍": "thumbs up"], order: ["👍"])
        try write(names: ["👍": "большой палец"], language: "ru", order: ["👍"])

        XCTAssertEqual(try rows(languages: ["ru-RU", "en-US"]).map(\.title), ["большой палец"])
        XCTAssertEqual(try rows(languages: ["xx-XX"]).map(\.title), ["thumbs up"])
    }

    func testARegionOfALanguageWinsOverTheLanguage() throws {
        try write(names: ["👍": "thumbs up"], order: ["👍"])
        try write(names: ["👍": "thumbs up, mate"], language: "en_AU", order: ["👍"])

        XCTAssertEqual(try rows(languages: ["en-AU"]).map(\.title), ["thumbs up, mate"])
    }

    func testMissingFilesSayTheCause() {
        XCTAssertThrowsError(try EmojiCatalog(resources: folder, languages: ["en"]).rows(tone: .none)) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "This Mac has no emoji names. Update macOS, or tell the spot's author.")
        }
    }

    func testARowTakesTheKeywordsOfItsEmoji() throws {
        try write(names: ["❤️": "red heart"], order: ["❤️"])
        try write(keywords: "❤\tlove\tred\n")

        XCTAssertEqual(try rows().first?.keywords, ["love", "red"])
    }

    func testATonedEmojiTakesTheKeywordsOfItsBase() throws {
        try write(names: ["👍": "thumbs up"], order: ["👍", "👍🏽"])
        try write(keywords: "👍\tgood\n")

        XCTAssertEqual(try rows(tone: .medium).first?.keywords, ["good"])
    }

    func testKeywordsComeInTheFirstLanguageThatHasThem() throws {
        try write(names: ["👍": "thumbs up"], order: ["👍"])
        try write(keywords: "👍\tgood\n")
        try write(keywords: "👍\tхорошо\n", language: "ru")

        XCTAssertEqual(try rows(languages: ["ru-RU", "en-US"]).first?.keywords, ["хорошо"])
        XCTAssertEqual(try rows(languages: ["xx-XX"]).first?.keywords, ["good"])
    }

    func testTheBundledKeywordsFindASmile() {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Keywords")

        XCTAssertTrue(GlyphKeywords(folder: folder, languages: ["en"]).of("😀").contains("smile"))
        XCTAssertTrue(GlyphKeywords(folder: folder, languages: ["en"]).of("→").contains("right"))
    }
}
