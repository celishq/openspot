import OpenspotCore
import SwiftUI

extension SettingsView {
    var lookPage: some View {
        Group {
            if let id = model.lookCard {
                bare { LookPage(model: model, book: book, target: model.lookStudio.target.flatMap { $0.spot == id ? $0 : nil } ?? .card(id), edit: book.lookEdit) }
            } else if let edit = book.lookEdit {
                bare { LookPage(model: model, book: book, target: .panel, edit: edit) }
            } else {
                title(of: .look)
                looks("Your Looks", book.looks.filter { !$0.isBuiltIn }, isYours: true)
                looks("Built-In", book.looks.filter(\.isBuiltIn), isYours: false)
            }
        }
        .task(id: book.looks) { await readSkins() }
    }

    private func readSkins() async {
        await model.lookStudio.shelf.read()
    }

    private func looks(_ name: String, _ items: [ListedTheme], isYours: Bool) -> some View {
        group(name) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: SpotTokens.pageTileGap), count: SpotTokens.pageLookColumns), spacing: SpotTokens.pageTileGap) {
                if isYours { makeTile }
                ForEach(items) { tile($0) }
            }
        }
    }

    private func lookTile<Face: View, More: View>(_ label: String, name: String, note: String? = nil, traits: AccessibilityTraits = .isButton, help: String, isMarked: Bool = false, action: @escaping () -> Void, edit: (() -> Void)? = nil, @ViewBuilder face: () -> Face, @ViewBuilder more: () -> More = { EmptyView() }) -> some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageLookThumbCorner)
        return VStack(spacing: SpotTokens.pageLookWords) {
            face()
                .overlay(shape.strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), lineWidth: SpotTokens.pageRim))
                .padding(isMarked ? SpotTokens.pageLookRing * 2 : 0)
                .overlay { if isMarked { SpotRoundShape(radius: SpotTokens.pageLookThumbCorner + SpotTokens.pageLookRing * 2).strokeBorder(Color.accentColor, lineWidth: SpotTokens.pageLookRing) } }
                .padding(isMarked ? 0 : SpotTokens.pageLookRing * 2)
                .contentShape(shape)
                .modifier(LookTileTaps(use: action, edit: edit))
            HStack(spacing: SpotTokens.pageRowGap) {
                HStack(spacing: SpotTokens.pageRowGap) {
                    if drafts[Self.draft(ofLook: name)] == nil {
                        Text(name)
                            .fontWeight(isMarked ? .semibold : .regular)
                            .lineLimit(1)
                    } else {
                        nameField(ofLook: name)
                    }
                    if let note {
                        Text(note)
                            .foregroundStyle(.secondary)
                            .layoutPriority(1)
                    }
                }
                    .font(SpotType.pageLine)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .modifier(LookTileTaps(use: action, edit: edit))
                more()
            }
            .padding(.horizontal, SpotTokens.pageLookRing * 2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(traits)
        .accessibilityAction(.default, action)
        .help(help)
    }

    private func tile(_ look: ListedTheme) -> some View {
        lookTile(
            look.isBuiltIn ? look.id : "\(look.id), yours",
            name: look.id,
            traits: look.id == book.chosenLook ? [.isButton, .isSelected] : .isButton,
            help: look.isBuiltIn ? "Use \(look.id)" : "Click to use \(look.id), double-click to edit it",
            isMarked: look.id == book.chosenLook,
            action: {
                if look.id != book.chosenLook { act { await $0.use(theme: look.id) } }
            },
            edit: look.isBuiltIn ? nil : { act { await $0.edit(look: look.id) } }
        ) {
            let colours = colorScheme == .dark ? look.colours.dark : look.colours.light
            if look.id == book.chosenLook, let coat = SpotSkinCoat.shared.worn, let picture = coat.picture {
                LookSkinThumb(coat: coat, picture: picture, colours: colours)
            } else if let skin = look.surfaces?.panel, skin.material != .flat || skin.picture != nil {
                LookThemedThumb(skin: skin, colours: colours, isDark: colorScheme == .dark)
            } else {
                LookThumb(look: look, isDark: colorScheme == .dark, showsPick: !look.isBuiltIn)
            }
        } more: {
            actions(of: look)
        }
        .onHover { isIn in if isIn { model.lookStudio.warm(theme: look.name) } }
        .accessibilityActions {
            if !look.isBuiltIn {
                Button("Edit") { act { await $0.edit(look: look.id) } }
                Button("Rename") { startRename(of: look) }
            }
            Button("Duplicate") { act { await $0.copyLook(look.id) } }
            if !look.isBuiltIn {
                Button("Move to Trash") { act { await $0.delete(theme: look.id) } }
            }
        }
        .contextMenu {
            if !look.isBuiltIn {
                Button("Edit") { act { await $0.edit(look: look.id) } }
                Button("Rename") { startRename(of: look) }
            }
            Button("Duplicate") { act { await $0.copyLook(look.id) } }
            if !look.isBuiltIn {
                Divider()
                trash(look)
            }
        }
    }

    private static func draft(ofLook name: String) -> String {
        "look:\(name)"
    }

    private func startRename(of look: ListedTheme) {
        drafts[Self.draft(ofLook: look.id)] = look.id
    }

    private func nameField(ofLook name: String) -> some View {
        let id = Self.draft(ofLook: name)
        return TextField("Name", text: Binding(get: { drafts[id] ?? name }, set: { drafts[id] = $0 }))
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .focused($field, equals: id)
            .task { field = id }
            .onSubmit { field = nil }
            .onKeyPress(.escape) {
                drafts[id] = nil
                field = nil
                return .handled
            }
            .onChange(of: field == id) { _, isTyping in
                guard !isTyping, let words = drafts[id] else { return }
                drafts[id] = nil
                act { await $0.rename(theme: name, to: words) }
            }
            .accessibilityLabel("Name of the look")
    }

    private func trash(_ look: ListedTheme) -> some View {
        Button(role: .destructive) { act { await $0.delete(theme: look.id) } } label: {
            Label { Text("Move to Trash").foregroundStyle(SpotTheme.settingsRemove) } icon: { SpotMenuSymbol.tinted("trash", SpotTheme.settingsRemove) }
        }
    }

    @ViewBuilder
    private func actions(of look: ListedTheme) -> some View {
        if look.isBuiltIn {
            Button { act { await $0.copyLook(look.id) } } label: {
                Image(systemName: "plus.square.on.square")
                    .imageScale(.large)
            }
            .buttonStyle(.borderless)
            .controlSize(.large)
            .foregroundStyle(.secondary)
            .help("Duplicate \(look.id)")
            .accessibilityLabel("Duplicate \(look.id)")
        } else {
            menu(of: look)
        }
    }

    private func menu(of look: ListedTheme) -> some View {
        Menu {
            Button("Edit", systemImage: "pencil") { act { await $0.edit(look: look.id) } }
            Button("Rename", systemImage: "character.cursor.ibeam") { startRename(of: look) }
            Button("Duplicate", systemImage: "plus.square.on.square") { act { await $0.copyLook(look.id) } }
            if !look.isBuiltIn {
                Divider()
                trash(look)
            }
        } label: {
            Image(systemName: "ellipsis")
                .imageScale(.large)
        }
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .controlSize(.large)
        .menuIndicator(.hidden)
        .fixedSize()
        .foregroundStyle(.secondary)
        .help("More for \(look.id)")
        .accessibilityLabel("More for \(look.id)")
    }

    private var makeTile: some View {
        lookTile("New Look", name: "New Look", help: "Make a look from the one in use", action: { act { await $0.makeLook() } }) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { Image(systemName: "plus").font(.title2).foregroundStyle(.secondary) }
                .background(SpotRoundShape(radius: SpotTokens.pageLookThumbCorner).strokeBorder(Color.primary.opacity(SpotTheme.settingsStepFill), style: StrokeStyle(lineWidth: SpotTokens.pageRim, dash: SpotTokens.pageLookDash)))
        }
        .foregroundStyle(.secondary)
        .contextMenu {
            Button("Describe a Look…") { isThemeAsked = true }
        }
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
