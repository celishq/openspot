import OpenspotCore
import SwiftUI

struct LookColours: View {
    let palettes: [[LookColourRole: String]]
    let colour: (LookColourRole, Bool) -> String
    let set: ([LookColourRole: String], Bool) -> Void
    @Binding var isDark: Bool
    var picture: SpotWornSkin?

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageLookBlockGap) {
            LookBlock {
                let scheme = scheme
                LookColourWheel(
                    hexes: Dictionary(uniqueKeysWithValues: LookColourRole.allCases.map { ($0, colour($0, scheme)) }),
                    palettes: palettes, isDark: scheme
                ) { set($0, scheme) }
                .overlay(alignment: .topTrailing) { if picture == nil { mode } }
            }
        }
    }

    private var mode: some View {
        Button {
            isDark.toggle()
        } label: {
            Image(systemName: isDark ? "moon.fill" : "sun.max.fill")
                .imageScale(.large)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.borderless)
        .help(isDark ? "Showing the colours for Dark. Click for Light." : "Showing the colours for Light. Click for Dark.")
        .accessibilityLabel(isDark ? "Dark colours" : "Light colours")
    }

    private var scheme: Bool {
        picture.map { !$0.isLight } ?? isDark
    }

    static func palettes(from looks: [ListedTheme], isDark: Bool) -> [[LookColourRole: String]] {
        var seen = Set<[String]>()
        let all = looks.compactMap { look -> [LookColourRole: String]? in
            let colours = isDark ? look.colours.dark : look.colours.light
            let palette = Dictionary(uniqueKeysWithValues: LookColourRole.allCases.map { ($0, $0.colour(in: colours).sample.text) })
            return seen.insert(LookColourRole.allCases.compactMap { palette[$0] }).inserted ? palette : nil
        }
        return Array(all.prefix(SpotTokens.pageLookPicks))
    }
}
