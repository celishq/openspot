import OpenspotCore
import SwiftUI

struct LookColourWheel: View {
    let hexes: [LookColourRole: String]
    let palettes: [[LookColourRole: String]]
    let isDark: Bool
    let set: ([LookColourRole: String]) -> Void
    @State private var draft: ColourHarmony?
    @State private var role = LookColourRole.selection
    @State private var keepsHarmony = true
    @State private var grip: CGSize?
    @State private var typed = ""
    @State private var rolls = 0

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageLookColourGap) {
            wheel
                .frame(maxWidth: .infinity)
                .padding(.top, SpotTokens.pageLookKnobLabel)
            brightness
            HStack(spacing: SpotTokens.pageRowGap) {
                Toggle("Keep harmony", isOn: $keepsHarmony)
                    .toggleStyle(.checkbox)
                    .help("Turn the other colours with the one you drag, so they keep matching")
                Spacer()
                Button {
                    rolls += 1
                    set(ColourHarmony.shuffled(isDark: isDark) { Double.random(in: 0..<1) }.hexes)
                } label: {
                    Label("Shuffle", systemImage: "dice")
                        .symbolEffect(.bounce, value: rolls)
                }
                .help("Try a new set of matching colours")
            }
            hex
            if !palettes.isEmpty {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: SpotTokens.pageLookPalette), spacing: SpotTokens.pageRowGap)], alignment: .leading, spacing: SpotTokens.pageRowGap) {
                    ForEach(palettes.indices, id: \.self) { palette(palettes[$0]) }
                }
            }
        }
        .onChange(of: hexes) {
            guard grip == nil, hexes != draft?.hexes else { return }
            draft = nil
            typed = ""
        }
        .onChange(of: role) { typed = "" }
    }

    private var shown: ColourHarmony {
        draft ?? ColourHarmony(hexes: hexes)
    }

    private var wheel: some View {
        let side = SpotTokens.pageLookWheel, harmony = shown
        return ZStack {
            Circle().fill(Self.hues)
            Circle().fill(RadialGradient(colors: SpotTheme.settingsWheelWhite, center: .center, startRadius: .zero, endRadius: side / 2))
            Circle().fill(SpotTheme.settingsWheelShade.opacity(1 - (harmony.points[role]?.brightness ?? 1)))
            ForEach(LookColourRole.allCases) { other in
                if other != role, let point = harmony.points[other] { knob(other, point, side: side) }
            }
            if let point = harmony.points[role] { knob(role, point, side: side) }
        }
        .frame(width: side, height: side)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { aim($0, side: side) }
                .onEnded { _ in
                    grip = nil
                    commit()
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Colour wheel")
    }

    private func knob(_ owner: LookColourRole, _ point: ColourWheelPoint, side: CGFloat) -> some View {
        let isHeld = owner == role
        let size = SpotTokens.pageLookWheelKnob * (isHeld ? SpotTokens.pageLookKnobGrow : 1)
        return Circle()
            .fill(ThemeColor.hex(point.colour).color)
            .overlay(Circle().strokeBorder(SpotTheme.settingsWheelKnob, lineWidth: SpotTokens.pageLookWheelRim))
            .shadow(radius: SpotTokens.pageLookWheelRim)
            .frame(width: size, height: size)
            .overlay(alignment: .top) {
                Text(owner.title)
                    .font(SpotType.detail.weight(isHeld ? .semibold : .regular))
                    .padding(.horizontal, SpotTokens.pageLookWords)
                    .background(.regularMaterial, in: Capsule())
                    .fixedSize()
                    .alignmentGuide(.top) { $0[.bottom] + SpotTokens.pageLookWords }
            }
            .position(Self.spot(of: point, side: side))
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(owner.title)
            .accessibilityValue(point.colour.text)
            .accessibilityAddTraits(isHeld ? .isSelected : [])
    }

    private var brightness: some View {
        HStack(spacing: SpotTokens.pageRowGap) {
            Text(role.title)
                .font(SpotType.pageLine)
                .frame(width: SpotTokens.pageLookRoleWidth, alignment: .leading)
            Image(systemName: "sun.min").foregroundStyle(.secondary)
            Slider(value: Binding(get: { shown.points[role]?.brightness ?? 1 }, set: { value in
                var next = shown
                next.shade(role, to: value)
                draft = next
            }), in: 0...1) { isEditing in
                if !isEditing { commit() }
            }
            .accessibilityLabel("\(role.title) brightness")
            Image(systemName: "sun.max").foregroundStyle(.secondary)
        }
    }

    private var hex: some View {
        HStack(spacing: SpotTokens.pageRowGap) {
            Circle()
                .fill(shown.points[role].map { ThemeColor.hex($0.colour).color } ?? .clear)
                .overlay(Circle().strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), lineWidth: SpotTokens.pageRim))
                .frame(width: SpotTokens.pageLookPick, height: SpotTokens.pageLookPick)
            TextField("", text: Binding(get: { typed.isEmpty ? shown.points[role].map { $0.colour.text } ?? "" : typed }, set: { typed = $0 }))
                .textFieldStyle(.plain)
                .font(SpotType.pageLine.monospaced())
                .frame(width: SpotTokens.pageLookHexWidth)
                .onSubmit { take(typed) }
                .accessibilityLabel("\(role.title) hex colour")
            Spacer()
            Button {
                Task {
                    guard let picked = await SpotColorPick.pick() else { return }
                    take(picked.text)
                }
            } label: {
                Image(systemName: "eyedropper")
            }
            .help("Pick a colour from the screen")
            .accessibilityLabel("Pick a colour from the screen")
        }
    }

    private func palette(_ colours: [LookColourRole: String]) -> some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageLookRailCorner)
        let isChosen = LookColourRole.allCases.allSatisfy { colours[$0] == hexes[$0] }
        return HStack(spacing: .zero) {
            ForEach(LookColourRole.allCases) { owner in
                (ThemeColor(text: colours[owner] ?? "")?.color ?? .clear)
            }
        }
        .frame(height: SpotTokens.pageLookPick)
        .clipShape(shape)
        .overlay(shape.stroke(isChosen ? Color.accentColor : Color.primary.opacity(SpotTheme.settingsStepFill), lineWidth: isChosen ? SpotTokens.pageLookRing : SpotTokens.pageRim))
        .contentShape(shape)
        .onTapGesture { set(colours) }
        .help(LookColourRole.allCases.compactMap { colours[$0] }.joined(separator: " · "))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Colours of a look")
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default) { set(colours) }
    }

    private func aim(_ drag: DragGesture.Value, side: CGFloat) {
        let harmony = shown
        if grip == nil { grab(at: drag.startLocation, in: harmony, side: side) }
        let half = side / 2, offset = grip ?? .zero
        let at = CGPoint(x: drag.location.x + offset.width, y: drag.location.y + offset.height)
        var next = harmony
        next.move(role, to: ColourWheelPoint(atX: (at.x - half) / half, y: (at.y - half) / half, brightness: 1), keepsHarmony: keepsHarmony)
        draft = next
    }

    private func grab(at start: CGPoint, in harmony: ColourHarmony, side: CGFloat) {
        let reach = SpotTokens.pageLookWheelKnob
        let near = harmony.points
            .map { (role: $0.key, place: Self.spot(of: $0.value, side: side)) }
            .map { (role: $0.role, place: $0.place, distance: hypot($0.place.x - start.x, $0.place.y - start.y) - ($0.role == role ? reach / 2 : 0)) }
            .filter { $0.distance <= reach }
            .min { $0.distance < $1.distance }
        if let near {
            role = near.role
            grip = CGSize(width: near.place.x - start.x, height: near.place.y - start.y)
        } else {
            grip = .zero
        }
    }

    private func commit() {
        guard let draft else { return }
        set(draft.hexes)
    }

    private func take(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard let colour = ThemeColor(text: trimmed.hasPrefix("#") ? trimmed : "#" + trimmed)?.sample else { return }
        let point = ColourWheelPoint(of: colour)
        var next = shown
        next.move(role, to: point, keepsHarmony: false)
        next.shade(role, to: point.brightness)
        draft = next
        typed = colour.text
        commit()
    }

    private static func spot(of point: ColourWheelPoint, side: CGFloat) -> CGPoint {
        let half = side / 2, place = point.place
        return CGPoint(x: half + place.x * half, y: half + place.y * half)
    }

    private static let hues = AngularGradient(
        colors: (0...SpotTokens.pageLookWheelHues).map { step in
            let hue = 1 - Double(step) / Double(SpotTokens.pageLookWheelHues)
            return ThemeColor.hex(ColourWheelPoint(hue: hue.truncatingRemainder(dividingBy: 1), saturation: 1, brightness: 1).colour).color
        },
        center: .center
    )
}
