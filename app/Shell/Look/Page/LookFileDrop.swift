import OpenspotCore
import SwiftUI
import UniformTypeIdentifiers

struct LookFileDrop: ViewModifier {
    let isOn: Bool
    let take: (URL) async -> Void
    @State private var isTargeted = false

    func body(content: Content) -> some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageLookBlockCorner)
        content
            .overlay {
                if isTargeted {
                    shape
                        .fill(Color.accentColor.opacity(SpotTheme.settingsChosenFill))
                        .overlay(shape.strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: SpotTokens.pageLookRing, dash: [SpotTokens.lookDropDash, SpotTokens.lookDropDash])))
                        .allowsHitTesting(false)
                }
            }
            .dropDestination(for: URL.self) { urls, _ in
                guard isOn, let url = urls.first(where: Self.isPicture) else { return false }
                Task {
                    let isOpen = url.startAccessingSecurityScopedResource()
                    defer { if isOpen { url.stopAccessingSecurityScopedResource() } }
                    await take(url)
                }
                return true
            } isTargeted: { isOver in
                let next = isOver && isOn
                if next != isTargeted { isTargeted = next }
            }
    }

    private static func isPicture(_ url: URL) -> Bool {
        url.isFileURL && UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true
    }
}
