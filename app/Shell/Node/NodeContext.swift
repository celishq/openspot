import OpenspotCore
import SwiftUI

extension EnvironmentValues {
    @Entry var spotNode = NodeContext()
}

struct NodeContext: @MainActor Equatable {
    var variants: Set<Style.Variant> = [.sheet]
    var isStill = false
    var host: any NodeHost = StillHost()
    var panel: SheetParts?
    var focus: FocusState<String?>.Binding?

    @MainActor static func == (one: NodeContext, other: NodeContext) -> Bool {
        one.variants == other.variants && one.isStill == other.isStill && one.panel == other.panel && one.host.isSame(as: other.host)
    }
}
