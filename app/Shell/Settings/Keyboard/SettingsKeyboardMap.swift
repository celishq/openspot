import AppKit
import OpenspotCore
import SwiftUI

struct SettingsKeyboardMap: View {
    let map: ShortcutMap
    let book: SettingsBook

    private static let keyboard = Keyboard.mac

    var body: some View {
        let layer = book.keyboard.layer(in: map)
        VStack(alignment: .leading, spacing: SpotTokens.pageKeyLineGap) {
            Color.clear
                .aspectRatio(Self.keyboard.size, contentMode: .fit)
                .overlay {
                    GeometryReader { space in keys(in: layer, unit: space.size.width / Self.keyboard.size.width) }
                }
            SettingsKeyLine(map: map, layer: layer, book: book)
        }
        .padding(.vertical, SpotTokens.pageRowGap)
    }

    private func keys(in layer: Shortcut.Modifiers, unit: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Self.keyboard.keys) { key in
                let use = map.use(of: key, in: layer)
                SettingsKeyFace(
                    label: key.label, look: use.look, owner: use.owner,
                    isOn: key.modifier.map(layer.contains) ?? false,
                    hasDot: key.modifier.map { map.count(of: $0) > 0 } ?? false,
                    spot: use.owner.flatMap { book.spots.standing($0.spot)?.spot },
                    unit: unit,
                    ring: SettingsKeyRing(key: key, map: map, keyboard: book.keyboard)
                )
                .padding(unit * SpotTokens.pageKeyGapShare / 2)
                .frame(width: key.frame.width * unit, height: key.frame.height * unit)
                .offset(x: key.frame.minX * unit, y: key.frame.minY * unit)
                .zIndex(use.owner == nil ? 0 : 1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(use.label) \(use.words)")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { press(key, in: layer) }
            }
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            if case .active(let point) = phase { book.keyboard.point(at: key(at: point, unit: unit)) } else { book.keyboard.point(at: nil) }
        }
        .gesture(SpatialTapGesture().onEnded { tap in key(at: tap.location, unit: unit).map { press($0, in: layer) } })
    }

    private func key(at point: CGPoint, unit: CGFloat) -> KeyboardKey? {
        Self.keyboard.key(at: CGPoint(x: point.x / unit, y: point.y / unit))
    }

    private func press(_ key: KeyboardKey, in layer: Shortcut.Modifiers) {
        if let modifier = key.modifier { return book.keyboard.toggle(modifier, in: map) }
        let use = map.use(of: key, in: layer)
        if let owner = use.owner { return book.point(at: owner) }
        guard use.look == .free, !map.unset.isEmpty, let trigger = key.trigger(in: layer) else { return }
        let picked = SettingsKeyMenu.pick(of: map.unset, for: use.label)
        book.keyboard.hold([])
        guard let picked else { return }
        Task { await book.set(picked, to: trigger.text) }
    }
}
