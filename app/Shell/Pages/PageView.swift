import OpenspotCore
import SwiftUI

protocol PageView: View {}

extension PageView {
    @ViewBuilder
    func title<Icon: View, Actions: View>(_ style: PageTitle, _ icon: Icon, _ title: String, _ line: String, link: PageLink? = nil, @ViewBuilder actions: () -> Actions) -> some View {
        switch style {
        case .heading:
            Section {} header: {
                VStack(alignment: .leading, spacing: SpotTokens.settingsTitleGap) {
                    Text(title)
                        .font(SpotType.settingsTitle)
                        .foregroundStyle(.primary)
                    if !line.isEmpty {
                        Text(line)
                            .font(SpotType.settingsPageLine)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.bottom, SpotTokens.settingsHeadingGap)
                .textCase(nil)
            }
        case .lead:
            if !line.isEmpty || link != nil {
                Section {} header: {
                    lineText(line, link)
                        .font(SpotType.settingsPageLine)
                        .textCase(nil)
                        .padding(.bottom, SpotTokens.settingsTrailingGap)
                }
            }
        case .header:
            Section {} header: {
                HStack(alignment: .center, spacing: SpotTokens.settingsCompactGap) {
                    icon
                    VStack(alignment: .leading, spacing: SpotTokens.settingsTitleGap) {
                        if !title.isEmpty {
                            Text(title)
                                .font(SpotType.settingsHeader)
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                        if !line.isEmpty || link != nil {
                            lineText(line, link)
                                .font(SpotType.settingsPageLine)
                        }
                    }
                    Spacer(minLength: SpotTokens.settingsTrailingGap)
                    HStack(spacing: SpotTokens.settingsValueGap) { actions() }
                        .controlSize(.large)
                        .fixedSize()
                }
                .padding(.bottom, SpotTokens.settingsHeadingGap)
                .textCase(nil)
            }
        case .card:
            Section {
                HStack(alignment: .center, spacing: SpotTokens.settingsCompactGap) {
                    icon
                    VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
                        Text(title)
                            .font(SpotType.settingsGroup)
                            .lineLimit(1)
                        if !line.isEmpty || link != nil {
                            lineText(line, link)
                                .font(SpotType.settingsLine)
                        }
                    }
                    Spacer(minLength: SpotTokens.settingsTrailingGap)
                    HStack(spacing: SpotTokens.settingsValueGap) { actions() }
                        .fixedSize()
                }
                .padding(.vertical, SpotTokens.settingsCompactPadding)
            }
        case .hero:
            Section {} header: {
                VStack(spacing: SpotTokens.settingsHeroGap) {
                    icon
                    if !title.isEmpty {
                        Text(title)
                            .font(SpotType.settingsHero)
                            .foregroundStyle(.primary)
                    }
                    if !line.isEmpty || link != nil {
                        lineText(line, link)
                            .font(SpotType.settingsPageLine)
                            .multilineTextAlignment(.center)
                    }
                    actions()
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, SpotTokens.settingsHeadingGap)
                .textCase(nil)
            }
        }
    }

    private func lineText(_ line: String, _ link: PageLink?) -> some View {
        let words: Text
        if let link {
            var title = AttributedString(link.title.replacingOccurrences(of: " ", with: "\u{00A0}"))
            title.link = PageTitle.linkURL
            words = Text("\(line) \(title)")
        } else {
            words = Text(line)
        }
        return words
            .foregroundStyle(.secondary)
            .tint(Color.accentColor)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.openURL, OpenURLAction { _ in
                link?.action()
                return .handled
            })
    }

    func bare<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        Section {} header: {
            content()
                .textCase(nil)
                .foregroundStyle(.primary)
        }
    }

    func setting<Control: View>(_ title: String, _ line: String, @ViewBuilder _ control: () -> Control) -> some View {
        HStack {
            titled(title, line)
            Spacer(minLength: SpotTokens.settingsValueGap)
            control()
        }
    }

    func group<Rows: View>(_ title: String?, @ViewBuilder _ rows: () -> Rows) -> some View {
        Section {
            rows()
        } header: {
            if let title {
                Text(title)
                    .font(SpotType.settingsGroup)
                    .foregroundStyle(.primary)
            }
        }
    }

    func disclosed<Rows: View>(_ title: String, isOpen: Binding<Bool>, @ViewBuilder _ rows: () -> Rows) -> some View {
        Section {
            if isOpen.wrappedValue {
                rows()
            }
        } header: {
            Button {
                isOpen.wrappedValue.toggle()
            } label: {
                HStack(spacing: SpotTokens.settingsValueGap) {
                    Image(systemName: isOpen.wrappedValue ? "chevron.down" : "chevron.right")
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.secondary)
                        .frame(width: SpotTokens.settingsDisclosure)
                    Text(title)
                        .font(SpotType.settingsGroup)
                        .foregroundStyle(.primary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .textCase(nil)
        }
    }

    func folding<Item: Identifiable, Line: View>(_ title: String, _ items: [Item], isFolded: Binding<Bool>, @ViewBuilder _ line: @escaping (Item) -> Line) -> some View {
        Section {
            ForEach(isFolded.wrappedValue ? Array(items.prefix(SpotTokens.foldedRows)) : items) { line($0) }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(SpotType.settingsGroup)
                    .foregroundStyle(.primary)
                Spacer(minLength: SpotTokens.settingsValueGap)
                if items.count > SpotTokens.foldedRows {
                    Button(isFolded.wrappedValue ? "Show All" : "Show Less") {
                        withAnimation(SpotMotion.fade(isShown: isFolded.wrappedValue)) { isFolded.wrappedValue.toggle() }
                    }
                    .buttonStyle(.link)
                    .foregroundStyle(Color.accentColor)
                }
            }
        }
    }

    func tiles<Tiles: View>(columns: Int = SpotTokens.pageTileColumns, @ViewBuilder _ tiles: () -> Tiles) -> some View {
        Section {} header: {
            VStack(alignment: .leading, spacing: SpotTokens.pageTileGap) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: SpotTokens.pageTileGap), count: columns), spacing: SpotTokens.pageTileGap) {
                    tiles()
                }
                .padding(.horizontal, -SpotTokens.pageTileBleed)
            }
            .textCase(nil)
            .foregroundStyle(.primary)
        }
    }

    func lines<Item: Identifiable, Line: View>(_ items: [Item], @ViewBuilder _ line: @escaping (Item) -> Line) -> some View {
        ForEach(items) { line($0) }
    }

    func row<Content: View>(action: @escaping () -> Void, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: SpotTokens.settingsRowGap) {
            content()
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .accessibilityAddTraits(.isButton)
    }

    func empty<Actions: View>(_ symbol: String, _ title: String, _ line: String, @ViewBuilder actions: () -> Actions = { EmptyView() }) -> some View {
        Section {
            VStack(spacing: SpotTokens.settingsHeroGap) {
                Image(systemName: symbol)
                    .font(SpotType.settingsEmptySymbol)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, SpotTokens.settingsHeroGap)
                Text(title)
                    .font(SpotType.settingsGroup)
                Text(line)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: SpotTokens.settingsValueGap) { actions() }
                    .padding(.top, SpotTokens.settingsHeroGap)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, SpotTokens.settingsEmptyPadding)
        }
    }

    func plain(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(.secondary)
    }

    func titled(_ title: String, _ line: String) -> some View {
        VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
            Text(title)
                .lineLimit(1)
            if !line.isEmpty {
                Text(line)
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    var chevron: some View {
        Image(systemName: "chevron.right")
            .font(SpotType.settingsChevron)
            .foregroundStyle(.tertiary)
    }
}
