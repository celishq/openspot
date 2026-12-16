import AppKit
import OpenspotCore
import SwiftUI

struct SettingsKeyboardMap: View {
    let map: ShortcutMap
    let book: SettingsBook

    private static let keyboard = Keyboard.mac

    var body: some View {
        let pressed = book.keyboard.pressed(in: map)
        let layer = pressed.layer
        VStack(alignment: .leading, spacing: SpotTokens.pageKeyLineGap) {
            Color.clear
                .aspectRatio(Self.keyboard.size, contentMode: .fit)
                .overlay {
                    GeometryReader { space in keys(pressed, unit: space.size.width / Self.keyboard.size.width) }
                }
            SettingsKeyLine(map: map, layer: layer, book: book)
        }
        .padding(.vertical, SpotTokens.pageRowGap)
    }

    private func keys(_ pressed: PressedModifiers, unit: CGFloat) -> some View {
        let layer = pressed.layer
        return ZStack(alignment: .topLeading) {
            ForEach(Self.keyboard.keys) { key in
                let use = map.use(of: key, in: layer)
                SettingsKeyFace(
                    label: key.label, look: use.look, owner: use.owner,
                    isOn: pressed.holds(key) || book.keyboard.clicked == key.id,
                    isHalf: key.frame.height < 1,
                    spot: use.owner.flatMap { book.spots.standing($0.spot)?.spot },
                    unit: unit,
                    ring: SettingsKeyRing(key: key, map: map, keyboard: book.keyboard)
                )
                .padding(unit * SpotTokens.pageKeyGapShare / 2)
                .frame(width: key.frame.width * unit, height: key.frame.height * unit)
                .offset(x: key.frame.minX * unit, y: key.frame.minY * unit)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(use.label) \(use.words)")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { press(key, in: layer) }
            }
        }
        .frame(width: Self.keyboard.size.width * unit, height: Self.keyboard.size.height * unit, alignment: .topLeading)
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
        if key.modifier != nil { return book.keyboard.toggle(key, in: map) }
        let use = map.use(of: key, in: layer)
        if let owner = use.owner {
            book.keyboard.click(key)
            return book.point(at: owner)
        }
        guard use.look == .free, !map.unset.isEmpty, let trigger = key.trigger(in: layer) else { return }
        book.keyboard.click(key)
        DispatchQueue.main.async {
            let picked = SettingsKeyMenu.pick(of: map.unset, for: use.label)
            book.keyboard.hold(PressedModifiers())
            book.keyboard.click(nil)
            guard let picked else { return }
            Task { await book.set(picked, to: trigger.text) }
        }
    }
}
