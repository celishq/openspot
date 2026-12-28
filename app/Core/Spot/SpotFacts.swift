import Foundation

public struct SpotFacts: Equatable, Sendable {
    public let id: String
    public let name: String
    public internal(set) var url: URL
    public let size: SpotSize
    public internal(set) var sizes = SpotSize.all
    public let headerIcon: Icon?
    let baseSymbol: String
    public let subtitle: String?
    public let refusesSheet: Bool
    public let hasSheet: Bool
    public let isFound: Bool
    public let isAttachmentSource: Bool
    public internal(set) var isAttachmentHidden = false
    public internal(set) var isMenuHidden = false
    public internal(set) var shipsOff = false
    public internal(set) var startsInMenuBar = false
    public internal(set) var floatsAtTextCursor = false
    public internal(set) var floatKey: Trigger?
    public internal(set) var takesSound = false
    public internal(set) var floatSize: CGSize?
    public internal(set) var isOff = false
    public internal(set) var order: Int
    public internal(set) var installDate: Date?
    public let host: HostSheet?
    public let growsFromField: Bool
    public internal(set) var mode: SpotMode
    public let dataName: String?
    public internal(set) var remoteSpot: RemoteSpot?
    public internal(set) var isOnPanel: Bool
    public let views: [String: String]
    public let viewDates: [String: Date]
    public internal(set) var uses: Set<SpotUse>
    public internal(set) var ownUses: Set<SpotUse>
    public internal(set) var actionUses: [String: Set<SpotUse>] = [:]
    public internal(set) var reasons: [SpotUse: String] = [:]
    public internal(set) var authorizedHosts: [AuthorizedHost: String] = [:]
    public internal(set) var listed: [SpotUse: [String: String]] = [:]
    public internal(set) var commands: [Manifest.Action]
    public let offeredActions: [OfferedAction]
    public internal(set) var actions: [Manifest.Action] = []
    public internal(set) var addedActions: Set<String> = []
    public let triggers: Manifest.Triggers
    public internal(set) var bindings: [Manifest.Binding] = []
    public internal(set) var events: [Manifest.Event] = []
    public let settings: [Manifest.Setting]
    public internal(set) var isBuiltIn = false
    public internal(set) var isCore = false
    public internal(set) var manifestNotes: [String] = []
    public internal(set) var neededMacOS = MacVersion.oldest
    public internal(set) var unknownKeys: [String] = []
    public internal(set) var localKeys: [String] = []
    public internal(set) var places: Set<SpotPlace> = [.panel]
    public let keywords: [String]
    public let editsSpots: Bool
    public let starts: SpotStart?
    public internal(set) var editedFile: URL?

    public var kinds: [BlockKind] {
        BlockKind.kinds(views: views)
    }

}
