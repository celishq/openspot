import AppKit
import OpenspotCore
import SwiftUI

extension SettingsView {
    var lookPage: some View {
        var seen = Set<String>()
        let spots = model.visible.compactMap { entry in entry.spot.headerSymbol.map { LookSpot(symbol: $0, name: entry.spot.name) } }
            .filter { NSImage(systemSymbolName: $0.symbol, accessibilityDescription: nil) != nil && seen.insert($0.symbol).inserted }
            .prefix(SpotTokens.settingsLookSpots)
        let samples = SpotTheme.settingsLookCards.map { LookSpot(symbol: $0.0, name: $0.1) }.filter { sample in !spots.contains { $0.symbol == sample.symbol } }
        let shown = Array((Array(spots) + samples).prefix(SpotTokens.settingsLookSpots))
        let staged = book.looks.first { $0.id == hoveredLook } ?? book.looks.first(where: \.isUsed)
        return Group {
            title(of: .look)
            if let staged {
                bare {
                    VStack(spacing: SpotTokens.settingsLookWords) {
                        SettingsStage(look: staged, wallpaper: blurredWallpaper, height: SpotTokens.settingsLookStage) { area in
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
                ForEach(book.looks) { tile($0) }
                makeTile
            }
        }
    }

    private func lookTile<Content: View>(_ label: String, traits: AccessibilityTraits = .isButton, help: String, isMarked: Bool = false, isDashed: Bool = false, action: @escaping () -> Void, @ViewBuilder content: () -> Content) -> some View {
        let shape = Capsule()
        return HStack(spacing: SpotTokens.settingsLookWords) {
            content()
        }
        .font(SpotType.settingsLine)
        .lineLimit(1)
        .padding(.horizontal, SpotTokens.settingsLookChipPadding)
        .frame(maxWidth: .infinity, minHeight: SpotTokens.settingsLookChip, alignment: .leading)
        .background(isDashed ? Color.clear : Color.primary.opacity(SpotTheme.settingsQuietFill), in: shape)
        .overlay {
            if isMarked {
                shape.strokeBorder(Color.accentColor, lineWidth: SpotTokens.settingsLookRing)
            } else if isDashed {
                shape.strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), style: StrokeStyle(lineWidth: SpotTokens.settingsRim, dash: SpotTokens.settingsLookDash))
            }
        }
        .padding(SpotTokens.pageTileGap / 2)
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(traits)
        .help(help)
    }

    private func tile(_ look: ListedTheme) -> some View {
        let swatch = colorScheme == .dark ? look.colours.dark : look.colours.light
        return lookTile(
            look.isBuiltIn ? look.id : "\(look.id), yours",
            traits: look.isUsed ? [.isButton, .isSelected] : .isButton,
            help: look.isUsed ? "\(look.id) is in use" : "Use \(look.id)",
            isMarked: look.isUsed,
            action: { if !look.isUsed { act { await $0.use(theme: look.id) } } }
        ) {
            Circle()
                .fill(swatch.background.color)
                .overlay(Circle().fill(swatch.accent.color).padding(SpotTokens.settingsLookSwatchRim))
                .overlay(Circle().strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), lineWidth: SpotTokens.settingsRim))
                .frame(width: SpotTokens.settingsLookSwatch, height: SpotTokens.settingsLookSwatch)
            Text(look.id)
                .fontWeight(look.isUsed ? .semibold : .regular)
            if !look.isBuiltIn {
                Image(systemName: "person.crop.circle")
                    .foregroundStyle(.secondary)
                    .help("Yours")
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
        lookTile("Make a Theme", help: "Describe a theme and get a prompt for your coding agent", isDashed: true, action: { isThemeAsked = true }) {
            Image(systemName: "plus")
                .frame(width: SpotTokens.settingsLookSwatch)
            Text("Make a Theme")
        }
        .foregroundStyle(.secondary)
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
}
