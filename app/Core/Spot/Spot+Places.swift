import Foundation

extension Spot {
    public func offers(_ place: SpotPlace) -> Bool {
        guard self.host == nil else { return false }
        switch place.source {
        case .manifest: return place == .search ? self.joinsSearch || self.isFound : self.places.contains(place)
        case .card: return self.hasCard
        case .items: return self.showsRowsInSearch
        case .uses: return self.isAttachmentSource
        case .offers: return !self.isBuiltIn && !(header.takingActions.isEmpty && self.offeredActions.isEmpty)
        case .sheet: return self.hasSheet
        }
    }

    public var hasCard: Bool {
        !isOnlyAttachment && self.places.contains(.panel)
    }

    var isOnlyAttachment: Bool {
        Self.isOnlyAttachment(uses: self.uses, triggers: self.triggers)
    }

    static func isOnlyAttachment(uses: Set<SpotUse>, triggers: Manifest.Triggers) -> Bool {
        uses.contains(.attachment) && !triggers.opensSheet
    }

    public var showsRowsInSearch: Bool {
        self.places.contains(.search)
    }

    public var answersSearch: Bool {
        self.triggers.search
    }

    public var joinsSearch: Bool {
        self.showsRowsInSearch || self.answersSearch
    }

    public var lendsSearchRows: Bool {
        self.showsRowsInSearch && !self.triggers.showsOnPanel && self.triggers.every == nil
    }

    public var showsInSheet: Bool {
        self.triggers.opensSheet || self.lendsSearchRows
    }

    public var showsAtLaunch: Bool {
        self.triggers.events.contains(EventName.appLaunch)
    }

    public func runsOnOpen(over front: String?, feedsAttachment: Bool) -> Bool {
        self.triggers.opens(over: front) && (!self.isAttachmentSource || feedsAttachment && !self.isAttachmentHidden)
    }
}
