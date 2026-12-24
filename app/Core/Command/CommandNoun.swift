import Foundation

public struct CommandNoun: Sendable {
    public let name: String
    public let isListed: Bool
    public let guide: String?
    public let flags: [String]
    public let verbs: [CommandVerb]
    let loose: (@Sendable (_ verb: CommandVerb, _ rest: [String], _ spot: String) -> CallRule?)?

    init(_ name: String, isListed: Bool = true, guide: String? = nil, flags: [String] = [], verbs: [CommandVerb], loose: (@Sendable (_ verb: CommandVerb, _ rest: [String], _ spot: String) -> CallRule?)? = nil) {
        self.name = name
        self.isListed = isListed
        self.guide = guide
        self.flags = flags
        self.verbs = verbs
        self.loose = loose
    }

    public static let all: [CommandNoun] = [
        GuideCall.noun, HelpCall.noun, SpotCall.noun, ToastCall.noun, AttachmentCall.noun, SelectCall.noun, RouteCall.noun, SearchCall.noun, DesktopCall.noun, AliasCall.noun, StoreCall.noun, AuthorCall.noun, CheckCall.noun, RenderCall.noun,
        PlaygroundCall.noun, ColorCall.noun, FolderCall.noun, FileCall.noun, OpenFilesCall.noun, SettingCall.noun, ActionCall.noun, PromptCall.noun, AppCall.noun, AppsCall.noun, StateCall.noun, ThemeCall.noun, SetupCall.noun, BatchCall.noun,
        UpdateCall.noun, VersionCall.noun, AccountCall.noun, ClipboardCall.noun, BrowserCall.noun, SelectionCall.noun, FrontCall.noun, AccessCall.noun, TranslateCall.noun, ImageCall.noun, LinkCall.noun, DateCall.noun, EmojiCall.noun,
        SymbolsCall.noun, WindowCall.noun, ScreenCall.noun, CalendarCall.noun, RemindersCall.noun, PowerCall.noun, BluetoothCall.noun, DisplayCall.noun, HelperCall.noun, TimerCall.noun, SchemaCall.noun, RunCall.noun, PipeCall.noun, EmitCall.noun, TypesCall.noun, CacheCall.noun, TimelineCall.noun, ServerCall.noun, ChannelCall.noun, SessionCall.noun, PanelCall.noun, MediaCall.noun
    ]

    func verb(of rest: [String]) -> CommandVerb? {
        verbs.filter { $0.matches(rest) }.max { $0.words.count < $1.words.count }
    }

    var shown: [CommandVerb] {
        isListed ? verbs : []
    }
}
