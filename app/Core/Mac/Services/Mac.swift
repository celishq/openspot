import Foundation

public struct Mac: Sendable {
    public var calendar: (any MacCalendar)?
    public var reminders: (any MacReminders)?
    public var clipboard: (any MacClipboard)?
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
    public var login: @Sendable () -> LoginItem?
    public var link: @Sendable () -> CommandLink?
    public var pickColor: (@MainActor @Sendable () async -> HexColor?)?
    public var pickFolder: (@MainActor @Sendable () async -> URL?)?
    public var guide: URL?
    public var frames: URL?
    public var theme: URL?
    public var quitApp: (@Sendable (String) async throws -> Void)?
    public var openText: (@MainActor @Sendable (URL) async -> Void)?
    public var openFiles: (@MainActor @Sendable ([URL]) async -> Void)?
    public var revealFiles: (@MainActor @Sendable ([URL]) async -> Void)?
    public var pictureLabels: (@Sendable (URL) async -> [String: Double])?
    public var locale: @Sendable () -> Locale

    public init(
        calendar: (any MacCalendar)? = nil,
        reminders: (any MacReminders)? = nil,
        clipboard: (any MacClipboard)? = nil,
        windows: (any MacWindows)? = nil,
        screen: (any MacScreen)? = nil,
        translation: (any MacTranslation)? = nil,
        images: (any MacImages)? = nil,
        links: (any MacLinks)? = nil,
        events: (any MacEvents)? = nil,
        power: (any MacPower)? = nil,
        bluetooth: (any MacBluetooth)? = nil,
        displays: (any MacDisplays)? = nil,
        reads: (any MacReads)? = nil,
        accesses: (any MacAccesses)? = nil,
        login: @escaping @Sendable () -> LoginItem? = { nil },
        link: @escaping @Sendable () -> CommandLink? = { nil },
        pickColor: (@MainActor @Sendable () async -> HexColor?)? = nil,
        pickFolder: (@MainActor @Sendable () async -> URL?)? = nil,
        guide: URL? = Bundle.main.url(forResource: "DOCS", withExtension: "md"),
        frames: URL? = Bundle.main.url(forResource: "Frames", withExtension: nil),
        theme: URL? = ThemeFolder.builtInURL,
        quitApp: (@Sendable (String) async throws -> Void)? = nil,
        openText: (@MainActor @Sendable (URL) async -> Void)? = nil,
        openFiles: (@MainActor @Sendable ([URL]) async -> Void)? = nil,
        revealFiles: (@MainActor @Sendable ([URL]) async -> Void)? = nil,
        pictureLabels: (@Sendable (URL) async -> [String: Double])? = nil,
        locale: @escaping @Sendable () -> Locale = { .autoupdatingCurrent }
    ) {
        self.locale = locale
        self.pictureLabels = pictureLabels
        self.calendar = calendar
        self.reminders = reminders
        self.clipboard = clipboard
        self.windows = windows
        self.screen = screen
        self.translation = translation
        self.images = images
        self.links = links
        self.events = events
        self.power = power
        self.bluetooth = bluetooth
        self.displays = displays
        self.reads = reads
        self.accesses = accesses
        self.login = login
        self.link = link
        self.pickColor = pickColor
        self.pickFolder = pickFolder
        self.guide = guide
        self.frames = frames
        self.theme = theme
        self.quitApp = quitApp
        self.openText = openText
        self.openFiles = openFiles
        self.revealFiles = revealFiles
    }

    static func part<Part>(_ part: Part?, _ name: String) throws -> Part {
        guard let part else { throw SpotError.fault("This Mac has no \(name).") }
        return part
    }
}
