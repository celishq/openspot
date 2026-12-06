import AppKit
import OpenspotCore
import SwiftUI

extension SettingsView {
    var lookPage: some View {
        let spots = model.visible.filter { NSImage(systemSymbolName: $0.spot.symbol, accessibilityDescription: nil) != nil }
            .prefix(SpotTokens.settingsLookSpots).map { LookSpot(symbol: $0.spot.symbol, name: $0.spot.name) }
        let shown = spots.isEmpty ? SpotTheme.settingsLookCards.map { LookSpot(symbol: $0.0, name: $0.1) } : Array(spots)
        let staged = book.looks.first { $0.id == hoveredLook } ?? book.looks.first(where: \.isUsed)
        return Group {
            title(of: .look)
            if let staged {
                bare {
                    VStack(spacing: SpotTokens.settingsLookWords) {
                        SettingsStage(look: staged, wallpaper: wallpaper, height: SpotTokens.settingsLookStage) { area in
                            let swatch = colorScheme == .dark ? staged.colours.dark : staged.colours.light
                            let panel = LookPanel(swatch: swatch, glass: staged.colours.glass, layout: staged.layout, spots: shown)
                            panel.scaleEffect(min(area.width / panel.size.width, area.height / panel.size.height) * SpotTokens.settingsLookFill)
                        }
                        Text(staged.id)
                            .font(SpotType.settingsGroup)
                    }
                    .padding(.bottom, SpotTokens.settingsHeadingGap)
                }
            }
            tiles(columns: SpotTokens.settingsLookColumns, gap: 0) {
                ForEach(Array(book.looks.enumerated()), id: \.element.id) { index, look in tile(look, spots: [shown[index % shown.count]]) }
                makeTile
            }
        }
    }

    private func lookTile<Picture: View, Name: View>(_ label: String, traits: AccessibilityTraits = .isButton, help: String, action: @escaping () -> Void, @ViewBuilder picture: () -> Picture, @ViewBuilder name: () -> Name) -> some View {
        VStack(spacing: SpotTokens.settingsLookWords) {
            picture()
            name()
        }
        .padding(SpotTokens.pageTileGap / 2)
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(traits)
        .help(help)
    }

    private func tile(_ look: ListedTheme, spots: [LookSpot]) -> some View {
        lookTile(
            look.isBuiltIn ? look.id : "\(look.id), yours",
            traits: look.isUsed ? [.isButton, .isSelected] : .isButton,
            help: look.isUsed ? "\(look.id) is in use" : "Use \(look.id)",
            action: { if !look.isUsed { act { await $0.use(theme: look.id) } } }
        ) {
            preview(look, spots: spots)
        } name: {
            HStack(spacing: SpotTokens.settingsLookWords) {
                if !look.isBuiltIn {
                    Image(systemName: "person.crop.circle")
                        .foregroundStyle(.secondary)
                        .help("Yours")
                }
                Text(look.id)
                    .font(SpotType.settingsLine)
                    .fontWeight(look.isUsed ? .semibold : .regular)
                    .foregroundStyle(look.isUsed ? .primary : .secondary)
                    .lineLimit(1)
            }
        }
        .onHover { isIn in
            if isIn { hoveredLook = look.id } else if hoveredLook == look.id { hoveredLook = nil }
        }
        .contextMenu {
            Button("Use") { act { await $0.use(theme: look.id) } }
                .disabled(look.isUsed)
            Button("Duplicate") { act { await $0.duplicate(theme: look.id) } }
            if !look.isBuiltIn {
                Divider()
                Button("Move to Trash") { act { await $0.delete(theme: look.id) } }
            }
        }
    }

    private var makeTile: some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageTileRadius)
        return lookTile("Make a Theme", help: "Describe a theme and get a prompt for your coding agent", action: { isThemeAsked = true }) {
            Image(systemName: "plus")
                .font(SpotType.settingsTitle)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .frame(height: SpotTokens.settingsLookHeight)
                .overlay(shape.strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), style: StrokeStyle(lineWidth: SpotTokens.settingsRim, dash: SpotTokens.settingsLookDash)))
        } name: {
            Text("Make a Theme")
                .font(SpotType.settingsLine)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    var themeForm: some View {
        VStack(alignment: .leading, spacing: SpotTokens.settingsSheetGap) {
            SettingsSheetTitle(title: "Make a theme", line: "Describe the look you want. Copy the prompt, and give it to your coding agent.")
            TextField("Warm colours, round corners, clear glass", text: $themeWish, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(SpotTokens.settingsWishLines, reservesSpace: true)
                .onChange(of: themeWish) { isThemeCopied = false }
            HStack(spacing: SpotTokens.settingsRowGap) {
                Spacer()
                Button("Cancel") { isThemeAsked = false }
                    .keyboardShortcut(.cancelAction)
                Button(isThemeCopied ? "✓ Copied" : "Copy Prompt") { copyThemePrompt() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: .command)
            }
            .controlSize(.large)
            .padding(.top, SpotTokens.settingsSheetTop)
        }
        .settingsSheet()
    }

    private func copyThemePrompt() {
        let words = themeWish
        act { book in
            guard let prompt = await book.themePrompt(words: words) else { return }
            try? SpotClipboard().copy(text: prompt)
            isThemeCopied = true
        }
    }

    private func preview(_ look: ListedTheme, spots: [LookSpot]) -> some View {
        let height = SpotTokens.settingsLookHeight
        let shape = SpotRoundShape(radius: SpotTokens.pageTileRadius)
        let isDark = colorScheme == .dark
        let ring = SpotRoundShape(radius: SpotTokens.pageTileRadius + SpotTokens.settingsLookRing + SpotTokens.settingsLookRingGap)
        return Color.clear
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .background { SettingsThemeGround(look: look, wallpaper: wallpaper) }
            .overlay {
                LookPictures.shared.picture(of: look, isDark: isDark, spots: spots)?
                    .resizable()
                    .scaledToFit()
                    .padding(height * (1 - SpotTokens.settingsLookFill) / 2)
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), lineWidth: SpotTokens.settingsRim))
            .overlay {
                if look.isUsed {
                    ring.strokeBorder(Color.accentColor, lineWidth: SpotTokens.settingsLookRing)
                        .padding(-(SpotTokens.settingsLookRing + SpotTokens.settingsLookRingGap))
                }
            }
        .task(id: LookPictures.Key(colours: look.colours, layout: look.layout, isDark: isDark, spots: spots)) { LookPictures.shared.draw(look, isDark: isDark, spots: spots) }
    }
}
