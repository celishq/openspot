import Foundation

public struct Mac: Sendable {
    public var calendar: (any MacCalendar)?
    public var reminders: (any MacReminders)?
    public var clipboard: (any MacClipboard)?
    public var apps: (any MacApps)?
    public var windows: (any MacWindows)?
    public var screen: (any MacScreen)?
    public var translation: (any MacTranslation)?
    public var images: (any MacImages)?
    public var links: (any MacLinks)?
    public var events: (any MacEvents)?
    public var power: (any MacPower)?
    public var bluetooth: (any MacBluetooth)?
    public var displays: (any MacDisplays)?
    public var reads: (any MacReads)?
    public var accesses: (any MacAccesses)?
    public var login: @Sendable () -> LoginItem? = { nil }
    public var link: @Sendable () -> CommandLink? = { nil }
    public var pickColor: (@MainActor @Sendable () async -> HexColor?)?
    public var pickFolder: (@MainActor @Sendable () async -> URL?)?
    public var guide: URL? = Bundle.main.url(forResource: "DOCS", withExtension: "md")
    public var frames: URL? = Bundle.main.url(forResource: "Frames", withExtension: nil)
    public var theme: URL? = ThemeFolder.builtInURL
    public var openText: (@MainActor @Sendable (URL) async -> Void)?
    public var openFiles: (@MainActor @Sendable ([URL]) async throws -> Void)?
    public var revealFiles: (@MainActor @Sendable ([URL]) async throws -> Void)?
    public var locale: @Sendable () -> Locale = { .autoupdatingCurrent }

    public static var bare: Mac { Mac() }

    static func part<Part>(_ part: Part?, _ name: String) throws -> Part {
        guard let part else { throw SpotError.fault("This Mac has no \(name).") }
        return part
    }
}
