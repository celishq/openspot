import OpenspotCore
import SwiftUI

extension EnvironmentValues {
    @Entry var spotLoads: StillLoads?
}

struct SpotLoad<Source: Hashable & Sendable>: ViewModifier {
    let source: Source
    let isDue: Bool
    let load: @MainActor () async -> Void
    @State private var part = UUID()
    @Environment(\.spotLoads) private var loads

    func body(content: Content) -> some View {
        let key = StillLoads.Key(part: part, source: source)
        let _ = isDue ? loads?.expect(key) : nil
        content.task(id: source) {
            await load()
            loads?.finish(key)
        }
    }
}

extension View {
    func spotLoad(id source: some Hashable & Sendable, isDue: Bool = true, _ load: @escaping @MainActor () async -> Void) -> some View {
        modifier(SpotLoad(source: source, isDue: isDue, load: load))
    }
}
