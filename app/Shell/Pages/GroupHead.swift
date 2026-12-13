import OpenspotCore
import SwiftUI

struct GroupHead<Marks: View, Link: View>: View {
    let title: String
    let line: String?
    let marks: Marks
    let link: Link

    init(_ title: String, line: String? = nil, @ViewBuilder marks: () -> Marks = { EmptyView() }, @ViewBuilder link: () -> Link = { EmptyView() }) {
        self.title = title
        self.line = line
        self.marks = marks()
        self.link = link()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.settingsTitleGap) {
            HStack(spacing: SpotTokens.groupGap) {
                Text(title)
                marks
                Spacer(minLength: 0)
                link
            }
            .font(SpotType.groupHead)
            .foregroundStyle(.secondary)
            if let line {
                Text(line)
                    .font(SpotType.settingsPageLine)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .textCase(nil)
    }
}
