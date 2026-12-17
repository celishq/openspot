import AppKit
import OpenspotCore
import SwiftUI

struct LookPage: View {
    let model: SpotsModel
    let book: SettingsBook
    let target: LookTarget
    let edit: LookEdit?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.pageHeight) private var pageHeight

    private var shelf: SkinShelf {
        model.lookStudio.shelf
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageSheetGap) {
            header
            if let id = target.id { status(of: id) }
            LookRail(tabs: LookTab.tabs(of: target), chosen: Binding(get: { LookTabs.shared.tab(of: target) }, set: { LookTabs.shared.choose($0, for: target) }))
            ScrollView {
                pane
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .contentMargins(.vertical, SpotTokens.pageRowGap, for: .scrollContent)
            .frame(minWidth: SpotTokens.pageLookPaneMin, maxWidth: .infinity)
            .frame(height: max(SpotTokens.pageLookPaneHeight, pageHeight - SpotTokens.pageLookChrome))
        }
        .padding(.vertical, SpotTokens.pageRowGap)
        .task(id: target) { await open() }
        .onDisappear { LookScheme.shared.isDark = nil }
    }

    private func open() async {
        let studio = model.lookStudio
        guard target != .panel else {
            await studio.aimAtPanel()
            studio.shelf.markUnchanged()
            if let skin = studio.shelf.skin { await LookMaterialCard.warm(skin) }
            return
        }
        LookTabs.shared.choose(.picture, for: target)
        await studio.aim(at: target)
        if let skin = studio.shelf.skin ?? studio.shelf.panel { await LookMaterialCard.warm(skin) }
    }

    private var isOwn: Bool {
        guard shelf.target == target, !shelf.follows else { return false }
        return target.id.flatMap { shelf.panel?.cardLooks[$0] } != nil
    }

    private var ownSkin: Skin? {
        shelf.target == target && !shelf.follows ? shelf.skin : nil
    }

    private func name(of id: String) -> String {
        model.entry(id)?.spot.name ?? id
    }

    @ViewBuilder
    private var header: some View {
        if LookPicking.shared.isChoosing {
            LookPickBar(picking: LookPicking.shared)
        } else {
            HStack(alignment: .center, spacing: SpotTokens.pageRowGap) {
                if let id = target.id {
                    LookPath(steps: steps) {
                        Text(name(of: id))
                            .font(SpotType.pageHero)
                    }
                } else {
                    LookPath(steps: [.init(title: "Appearance") { LookActions.leave(model: model) }]) {
                        titled
                    }
                }
                Spacer(minLength: SpotTokens.pageTrailingGap)
                LookActions(model: model)
            }
            .frame(minHeight: SpotTokens.pageLookBadge)
        }
    }

    private var steps: [LookPath<Text>.Step] {
        let model = model
        let leave = LookPath<Text>.Step(title: "Appearance") { LookActions.leave(model: model) }
        guard let theme = book.lookEdit?.title else { return [leave] }
        return [leave, .init(title: theme) {}]
    }

    private var titled: some View {
        HStack(alignment: .center, spacing: SpotTokens.pageRowGap) {
            badge
                .clipShape(SpotRoundShape(radius: SpotTokens.pageLookThumbCorner - SpotTokens.pageLookBadgeInset))
                .padding(SpotTokens.pageLookBadgeInset)
                .frame(width: SpotTokens.pageLookBadge, height: SpotTokens.pageLookBadge)
                .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: SpotRoundShape(radius: SpotTokens.pageLookThumbCorner))
                .overlay(SpotRoundShape(radius: SpotTokens.pageLookThumbCorner).strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), lineWidth: SpotTokens.pageRim))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: SpotTokens.pageHeroLine) {
                TextField("Name", text: Binding(get: { edit?.title ?? "" }, set: { title in book.changeLook { $0.title = title } }))
                    .textFieldStyle(.plain)
                    .font(SpotType.pageHero)
                    .labelsHidden()
                    .accessibilityLabel("Name of the look")
                Label("In use", systemImage: "checkmark.circle.fill")
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var badge: some View {
        if let coat = SpotSkinCoat.shared.worn, let picture = coat.picture, let edit {
            LookSkinThumb(coat: coat, picture: picture, colours: colorScheme == .dark ? edit.theme.colours.dark : edit.theme.colours.light)
        } else if let look = book.looks.first(where: { $0.name == edit?.name }) {
            LookThumb(look: look, isDark: colorScheme == .dark, showsPick: false)
        } else {
            Color.primary.opacity(SpotTheme.settingsQuietFill)
        }
    }

    private func status(of id: String) -> some View {
        HStack(spacing: SpotTokens.pageRowGap) {
            if isOwn {
                Text("\(name(of: id)) has a look of its own.")
                Spacer()
                Button("Use the Look of All Spots") {
                    let (model, target) = (model, target)
                    Task { await model.lookStudio.useAll(target) }
                }
                .disabled(shelf.isReading)
            } else {
                Text("\(name(of: id)) looks like all spots. A colour, a picture or a sticker gives it a look of its own.")
            }
        }
        .font(SpotType.pageLine)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var pane: some View {
        switch LookTabs.shared.tab(of: target) {
        case .colours: colours
        case .shape: shape
        case .picture: LookPictures(model: model, shelf: shelf, spot: target.id)
        case .material:
            if let id = target.id {
                LookMaterialPane(shelf: shelf, model: model, card: id, worn: ownSkin)
            } else {
                LookMaterialPane(shelf: shelf, model: model, worn: shelf.panel)
            }
        case .stickers: LookStickers(model: model, shelf: shelf, spot: target.id)
        case .spots: LookOwnSpots(model: model, shelf: shelf)
        }
    }

    private var isDark: Bool {
        LookScheme.shared.colorScheme(over: colorScheme) == .dark
    }

    private var scheme: Binding<Bool> {
        Binding(get: { isDark }, set: { LookScheme.shared.isDark = $0 })
    }

    @ViewBuilder
    private var colours: some View {
        if let id = target.id {
            cardColours(of: id)
        } else if let edit {
            LookColours(palettes: LookColours.palettes(from: book.looks.filter(\.isBuiltIn), isDark: isDark), colour: { role, isDark in edit.colour(role, isDark: isDark).sample.text }, set: { [book] hexes, isDark in
                book.changeLook { look in
                    for (role, hex) in hexes { look.set(role, isDark: isDark, hex: hex) }
                }
            }, isDark: scheme, picture: SpotSkinCoat.shared.worn.flatMap { $0.hasPhoto ? $0 : nil })
        }
    }

    private func cardColours(of id: String) -> some View {
        let (model, target, own) = (model, target, ownSkin?.colours)
        let picture = SpotSkinCoat.shared.worn(of: id).flatMap { $0.hasPhoto ? $0 : nil }
        return LookColours(palettes: LookColours.palettes(from: book.looks.filter(\.isBuiltIn), isDark: picture.map { !$0.isLight } ?? isDark), colour: { role, isDark in
            (own?.colour(role, isDark: isDark) ?? role.colour(in: isDark ? SpotTheme.loaded.dark : SpotTheme.loaded.light)).sample.text
        }, set: { hexes, isDark in
            Task { await model.lookStudio.colours(of: target, isDark: isDark, to: hexes) }
        }, isDark: scheme, picture: picture)
    }

    @ViewBuilder
    private var shape: some View {
        if let edit {
            LookBlock {
                ForEach(LookEdit.Measure.allCases) { measure in
                    VStack(alignment: .leading, spacing: SpotTokens.pageLookWords) {
                        HStack {
                            Text(measure.title)
                                .font(SpotType.pageLine)
                            Spacer()
                            Text(measure.words(edit.value(measure)))
                                .font(SpotType.pageLine)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: SpotTokens.pageLookValue, alignment: .trailing)
                        }
                        Slider(value: Binding(get: { edit.value(measure) }, set: { value in book.changeLook { $0.set(measure, to: (value / measure.step).rounded() * measure.step) } }), in: measure.range) { isEditing in
                            if measure == .speed, !isEditing { model.playLookMotion() }
                        }
                            .labelsHidden()
                            .accessibilityLabel(measure.title)
                    }
                }
            }
        }
    }
}
