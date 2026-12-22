import Foundation

public struct SpotState: Equatable, Sendable {
    public private(set) var title: String
    public private(set) var subtitle: String?
    public private(set) var icon: Icon?
    public private(set) var on: Bool?
    public private(set) var active: Bool?

    public var isActive: Bool {
        active == true
    }
    public private(set) var level: Double?
    public let min: Double?
    public let max: Double?
    public private(set) var isOnPanel: Bool
    public let control: String?
    public private(set) var face: ViewTree

    public init(
        title: String,
        subtitle: String? = nil,
        on: Bool? = nil,
        active: Bool? = nil,
        level: Double? = nil,
        min: Double? = nil,
        max: Double? = nil,
        isOnPanel: Bool = true,
        control: String? = nil,
        face: ViewTree = .empty
    ) {
        self.title = title
        self.subtitle = subtitle
        self.on = on
        self.active = active
        self.level = level
        self.min = min
        self.max = max
        self.isOnPanel = isOnPanel
        self.control = control
        self.face = face
    }

    func with(face: ViewTree) -> SpotState {
        var state = self
        state.face = face
        return state
    }

    public init(output: Frame, header: SpotState) {
        let block = output.root
        let detail = block?.fields.first { $0.key == "detail" }?.value
        let control = output.control
        var on: Bool?
        if case .toggle(let value)? = control?.control { on = value }
        if let value = block?.flag("active") { on = value }
        var level: (Double, Double, Double)?
        if case .slider(let value, let low, let high)? = output.valuePart?.control { level = (value, low, high) }
        self.init(
            title: block?.value("title") ?? header.title,
            subtitle: detail.map { $0.isEmpty ? nil : $0 } ?? header.subtitle,
            on: on,
            active: block?.flag("active"),
            level: level?.0,
            min: level?.1,
            max: level?.2,
            isOnPanel: header.isOnPanel,
            control: control?.id,
            face: output.face
        )
    }

    public func taking(_ output: Frame) -> SpotState {
        var next = self
        let part = output.parts.first { $0.id == control }
        if case .toggle(let value)? = part?.control { next.on = value }
        if case .slider(let value, _, _)? = (part ?? output.valuePart)?.control { next.level = value }
        return next
    }

    public func setting(_ value: String, of id: String) -> SpotState {
        var next = self
        next.face.set(value, of: id)
        return next
    }

    func leading(with icon: Icon) -> SpotState {
        var next = self
        if let control { next.face.lead(control, with: icon) }
        return next
    }

    public func switched(on: Bool) -> SpotState {
        var next = self
        next.on = on
        if let control { next.face.set(on ? "true" : "false", of: control) }
        return next
    }

    func changedParts(from other: SpotState) -> [String]? {
        var same = self
        same.face = other.face
        guard same == other else { return nil }
        return face.changedParts(from: other.face)
    }

    public struct Header: Equatable, Sendable {
        public let title: String?
        public let detail: String?
        public var icon: Icon? = nil
    }

    public func showing(title: String?, detail: String?, icon: Icon? = nil) -> SpotState {
        var next = self
        next.title = title ?? self.title
        next.subtitle = detail.map { $0.isEmpty ? nil : $0 } ?? subtitle
        next.icon = icon ?? self.icon
        return next
    }

    func onPanel(_ isOnPanel: Bool) -> SpotState {
        var next = self
        next.isOnPanel = isOnPanel
        return next
    }

    public func withLevel(_ value: Double) -> SpotState {
        var next = self
        next.level = Swift.min(Swift.max(value, self.min ?? 0), self.max ?? 100)
        return next
    }
}
