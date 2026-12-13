import OpenspotCore
import SwiftUI

extension SettingsView {
    var lookPage: some View {
        Group {
            title(of: .look)
            bare {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: SpotTokens.pageTileGap), count: SpotTokens.pageLookColumns), spacing: SpotTokens.pageTileGap) {
                    ForEach(book.looks) { tile($0) }
                    makeTile
                }
                .padding(.horizontal, -SpotTokens.pageTileBleed)
            }
        }
    }

    private func lookTile<Content: View>(_ label: String, traits: AccessibilityTraits = .isButton, help: String, isMarked: Bool = false, isDashed: Bool = false, action: @escaping () -> Void, @ViewBuilder content: () -> Content) -> some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageLookChip / 2)
        return HStack(spacing: SpotTokens.pageLookWords) {
            content()
        }
        .font(SpotType.pageLine)
        .lineLimit(1)
        .padding(.horizontal, SpotTokens.pageLookChipPadding)
        .frame(maxWidth: .infinity, minHeight: SpotTokens.pageLookChip, alignment: .leading)
        .background(isDashed ? Color.clear : Color.primary.opacity(SpotTheme.settingsQuietFill), in: shape)
        .overlay {
            if isMarked {
                shape.strokeBorder(Color.accentColor, lineWidth: SpotTokens.pageLookRing)
            } else if isDashed {
                shape.strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), style: StrokeStyle(lineWidth: SpotTokens.pageRim, dash: SpotTokens.pageLookDash))
            }
        }
        .contentShape(shape)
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
                .overlay(Circle().fill(swatch.accent.color).padding(SpotTokens.pageLookSwatchRim))
                .overlay(Circle().strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), lineWidth: SpotTokens.pageRim))
                .frame(width: SpotTokens.pageLookSwatch, height: SpotTokens.pageLookSwatch)
            Text(look.id)
                .fontWeight(look.isUsed ? .semibold : .regular)
            if !look.isBuiltIn {
                Image(systemName: "person.crop.circle")
                    .foregroundStyle(.secondary)
                    .help("Yours")
            }
        }
        .onHover { model.preview($0 ? look : nil) }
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
                .frame(width: SpotTokens.pageLookSwatch)
            Text("Make a Theme")
        }
        .foregroundStyle(.secondary)
    }

    var themeForm: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageSheetGap) {
            SettingsSheetTitle(title: "Make a theme", line: "Describe the look you want. Copy the prompt, and give it to your coding agent.")
            TextField("Warm colours, round corners, clear glass", text: $themeWish, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(SpotTokens.pageWishLines, reservesSpace: true)
                .onChange(of: themeWish) { isThemeCopied = false }
            HStack(spacing: SpotTokens.pageRowGap) {
                Spacer()
                Button("Cancel") { isThemeAsked = false }
                    .keyboardShortcut(.cancelAction)
                Button(isThemeCopied ? "✓ Copied" : "Copy Prompt") { copyThemePrompt() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: .command)
            }
            .controlSize(.large)
            .padding(.top, SpotTokens.pageSheetTop)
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
