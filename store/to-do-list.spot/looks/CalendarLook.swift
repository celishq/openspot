import SwiftUI

extension Style {
    /// A tear-off calendar, open on the day the sheet was made.
    @MainActor static let calendar: Style = {
        let ink = Color(red: 0.12, green: 0.12, blue: 0.13)
        return Style(material: AnyView(CalendarPaper()), isPaper: true, width: 256, minHeight: 340, insets: EdgeInsets(top: 0, leading: 22, bottom: 26, trailing: 22), titleFont: .custom("Georgia", size: 14), font: NSFont(name: "Georgia", size: 14) ?? .systemFont(ofSize: 14), ink: ink, faint: ink.opacity(0.42), tick: Color(red: 0.8, green: 0.16, blue: 0.13), gap: 12, row: 24, pad: 3.5, chrome: 200, top: { AnyView(CalendarHead(day: $0)) }, toolInk: .white, confetti: confetti)
    }()

    /// Teal and navy, across the wheel from the red of the head, with mustard and blush to warm them.
    private static let confetti = Scraps(colors: [0x1F6F78, 0x2F4B7C, 0x8DB596, 0xE8B04A, 0xF4CDBE], finish: .paper)
}

private struct CalendarPaper: View {
    var body: some View {
        ZStack {
            ForEach([3, 2, 1], id: \.self) { leaf in
                RoundedRectangle(cornerRadius: 5).fill(Color(white: 0.97 - Double(leaf) * 0.05)).offset(y: CGFloat(leaf) * 2.5).padding(.horizontal, CGFloat(leaf) * 1.2)
            }
            .shadow(color: .black.opacity(0.1), radius: 1, y: 1)
            RoundedRectangle(cornerRadius: 5).fill(Color(red: 0.995, green: 0.99, blue: 0.975))
            Grain(strength: 0.05).clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 12, y: 8)
    }
}

/// The red head of a tear-off calendar, over the number of the day.
private struct CalendarHead: View {
    let day: Date

    private func words(_ format: Date.FormatStyle) -> String { day.formatted(format) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Circle().fill(.black.opacity(0.35)).frame(width: 8, height: 8)
                Spacer()
                Text(words(Date.FormatStyle(locale: Sheet.locale).month(.wide)).uppercased()).font(.custom("Georgia-Bold", size: 12)).tracking(2.5).foregroundStyle(.white)
                Spacer()
                Circle().fill(.black.opacity(0.35)).frame(width: 8, height: 8)
            }
            .padding(.horizontal, 60)
            .frame(height: 38)
            .background(LinearGradient(colors: [Color(red: 0.86, green: 0.2, blue: 0.16), Color(red: 0.76, green: 0.13, blue: 0.11)], startPoint: .top, endPoint: .bottom))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5))
            Text(words(Date.FormatStyle(locale: Sheet.locale).day())).font(.system(size: 70, weight: .bold, design: .serif)).foregroundStyle(Color(red: 0.8, green: 0.16, blue: 0.13)).padding(.vertical, -6)
        }
        .allowsHitTesting(false)
    }
}
