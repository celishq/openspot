import XCTest
@testable import OpenspotCore

final class SystemSettingsSpotTests: RepoSpotsCase {
    func testSystemSettingsJoinsThePanelSearch() throws {
        let settings = try XCTUnwrap(try scan.spots.first { $0.name == "System Settings" })

        XCTAssertTrue(settings.places.contains(.search))
    }

    func testSystemSettingsReadsWhenThePanelOpens() throws {
        let read = try XCTUnwrap(try scan.spots.first { $0.name == "System Settings" }?.triggers)

        XCTAssertTrue(read.showsOnPanel)
    }

    func testTheSearchHoldsOnlyThePanesByDefault() async throws {
        try await withPanes { _ in
            let rows = try await self.rows()

            XCTAssertTrue(rows.contains { $0.title == "Звук" })
            XCTAssertFalse(rows.contains { $0.title == "Громкость" })
        }
    }

    func testAPaneAndItsSectionsAreRowsInTheLanguageOfTheMac() async throws {
        try await withPanes(settings: ["sections": "true"]) { home in
            let panes = home.appendingPathComponent("panes")
            let rows = try await self.rows()

            let pane = try XCTUnwrap(rows.first { $0.title == "Звук" })
            XCTAssertEqual(pane.subtitle, "System Settings")
            XCTAssertEqual(pane.iconFile, panes.appendingPathComponent("Sound.appex").path)
            let section = try XCTUnwrap(rows.first { $0.title == "Громкость" })
            XCTAssertEqual(section.subtitle, "System Settings › Звук")
            XCTAssertEqual(section.keywords, ["громко", "тихо"])
            XCTAssertEqual(section.fields.first { $0.key == "data.place" }?.value, "Звук")
            XCTAssertNil(pane.fields.first { $0.key == "data.place" })
            XCTAssertEqual(section.iconFile, pane.iconFile)
        }
    }

    func testAPaneWithACodeNameTakesTheNamesOfItsSidebarAndASymbol() async throws {
        try await withPanes { _ in
            let rows = try await self.rows()

            XCTAssertEqual(rows.filter { $0.subtitle == "System Settings" }.map(\.title).sorted(), ["Аккумулятор", "Звук", "Энергия"])
            let battery = try XCTUnwrap(rows.first { $0.title == "Аккумулятор" })
            XCTAssertNil(battery.iconFile)
            XCTAssertEqual(battery.symbol, "gearshape")
        }
    }

    func testAPickOpensTheSectionOfItsPane() async throws {
        try await withPanes(settings: ["sections": "true"]) { home in
            let settings = try XCTUnwrap(try self.scan.spots.first { $0.name == "System Settings" })
            let rows = try await self.rows()
            let section = try XCTUnwrap(rows.first { $0.title == "Громкость" })

            _ = try await settings.perform("press", input: "input.openspot.item=\(section.run)\n", timeout: 60)

            let opened = try String(contentsOf: home.appendingPathComponent("opened"), encoding: .utf8)
            XCTAssertEqual(opened, "x-apple.systempreferences:com.apple.Sound-Settings.extension?volume\n")
        }
    }

    private func rows() async throws -> [SpotItem] {
        let settings = try XCTUnwrap(try scan.spots.first { $0.name == "System Settings" })
        let output = try await settings.items(timeout: 60)
        XCTAssertEqual(output.errors, [])
        return output.items
    }

    private func withPanes(settings: [String: String] = [:], _ body: @escaping (URL) async throws -> Void) async throws {
        try await withPrivateHome(settings: settings) { folder in
            let panes = folder.appendingPathComponent("panes")
            try Self.pane("Sound", in: panes, info: ["CFBundleIdentifier": "com.apple.Sound-Settings.extension", "CFBundleName": "Sound", "CFBundleIcons": [:]],
                          names: ["en": ["CFBundleDisplayName": "Sound"], "ru": ["CFBundleDisplayName": "Звук"]],
                          terms: ["ru": ["volume": ["localizableStrings": [["title": "Громкость", "index": "громко, тихо"]]]]])
            try Self.pane("PowerPreferences", in: panes, info: [
                "CFBundleIdentifier": "com.apple.Battery-Settings.extension", "CFBundleName": "PowerPreferences", "CFBundleDisplayName": "PowerPreferences",
                "Sidebar": [["sidebar-name": "ENERGY", "predicate": "battery != YES"], ["sidebar-name": "BATTERY", "predicate": "battery == YES"]]
            ], strings: ["ru": ["BATTERY": "Аккумулятор", "ENERGY": "Энергия"]])
            try Self.pane("HeadphoneSettingsExtension", in: panes, info: ["CFBundleIdentifier": "com.apple.HeadphoneSettings", "CFBundleDisplayName": "HeadphoneSettingsExtension"])
            try Self.pane("Widget", in: panes, info: ["CFBundleIdentifier": "com.apple.Widget", "CFBundleDisplayName": "Widget"], point: "com.apple.widgetkit-extension")
            try "#!/bin/sh\nprintf '(\\n    \"ru-RU\",\\n    en\\n)\\n'\n".writeScript(to: folder.appendingPathComponent("tools/defaults"))
            try await TestEnvironment.with(["SETTINGS_PANES": panes.path]) {
                try await body(folder)
            }
        }
    }

    private static func pane(_ name: String, in folder: URL, info: [String: Any], names: [String: Any]? = nil, strings: [String: Any]? = nil,
                             terms: [String: [String: Any]] = [:], point: String = "com.apple.Settings.extension.ui") throws {
        let contents = folder.appendingPathComponent("\(name).appex/Contents")
        let resources = contents.appendingPathComponent("Resources")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        var info = info
        info["EXAppExtensionAttributes"] = ["EXExtensionPointIdentifier": point]
        try write(info, to: contents.appendingPathComponent("Info.plist"))
        if let names { try write(names, to: resources.appendingPathComponent("InfoPlist.loctable")) }
        if let strings { try write(strings, to: resources.appendingPathComponent("Localizable.loctable")) }
        for (language, table) in terms {
            let lproj = resources.appendingPathComponent("\(language).lproj")
            try FileManager.default.createDirectory(at: lproj, withIntermediateDirectories: true)
            try write(table, to: lproj.appendingPathComponent("\(name).searchTerms"))
        }
    }

    private static func write(_ value: Any, to url: URL) throws {
        try PropertyListSerialization.data(fromPropertyList: value, format: .binary, options: 0).write(to: url)
    }
}
