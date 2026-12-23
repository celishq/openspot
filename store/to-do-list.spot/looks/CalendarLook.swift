import SwiftUI

extension Style {
    /// A tear-off calendar, open on the day the sheet was made.
    @MainActor static func calendar(_ shade: CalendarShade) -> Style {
        let ink = Color(red: 0.12, green: 0.12, blue: 0.13)
        return Style(material: AnyView(CalendarPaper().drawn()), isPaper: true, width: 256, minHeight: 340, insets: EdgeInsets(top: 0, leading: 22, bottom: 26, trailing: 22), titleFont: .custom("Georgia", size: 14), font: NSFont(name: "Georgia", size: 14) ?? .systemFont(ofSize: 14), ink: ink, faint: ink.opacity(0.42), tick: shade.print, gap: 12, row: 24, pad: 3.5, chrome: 200, head: .page(shade), toolInk: .white, confetti: Scraps(colors: shade.confetti, finish: .paper))
    }
}

/// One color of the calendar, as calendars are printed: the ink of the day and the ticks, the band of the month, lit from
/// above, and its confetti, from across the wheel with a warm piece or two.
struct CalendarShade {
    let print: Color
    let band: [Color]
    let confetti: [Int]

    static let all = Shades<CalendarShade>(all: [
        .red: CalendarShade(
            print: Color(red: 0.8, green: 0.16, blue: 0.13),
            band: [Color(red: 0.86, green: 0.2, blue: 0.16), Color(red: 0.76, green: 0.13, blue: 0.11)],
            confetti: [0x1F6F78, 0x2F4B7C, 0x8DB596, 0xE8B04A, 0xF4CDBE]
        ),
        .blue: CalendarShade(
            print: Color(red: 0.14, green: 0.34, blue: 0.62),
            band: [Color(red: 0.17, green: 0.39, blue: 0.69), Color(red: 0.11, green: 0.3, blue: 0.57)],
            confetti: [0xD9603B, 0xE8B04A, 0xF4CDBE, 0x9C3B4A, 0x8DB596]
        ),
        .green: CalendarShade(
            print: Color(red: 0.16, green: 0.45, blue: 0.3),
            band: [Color(red: 0.2, green: 0.5, blue: 0.34), Color(red: 0.13, green: 0.41, blue: 0.27)],
            confetti: [0xB8433F, 0xE8B04A, 0xF4CDBE, 0x2F4B7C, 0x7A4E8C]
        ),
        .pink: CalendarShade(
            print: Color(red: 0.83, green: 0.3, blue: 0.47),
            band: [Color(red: 0.89, green: 0.37, blue: 0.53), Color(red: 0.79, green: 0.27, blue: 0.44)],
            confetti: [0x1F6F78, 0x2F4B7C, 0x8DB596, 0xE8B04A, 0xF7EBD8]
        ),
        .purple: CalendarShade(
            print: Color(red: 0.41, green: 0.27, blue: 0.62),
            band: [Color(red: 0.46, green: 0.32, blue: 0.68), Color(red: 0.36, green: 0.23, blue: 0.57)],
            confetti: [0xE8B04A, 0x8DB596, 0xD9775B, 0x1F6F78, 0xF7EBD8]
        ),
        .graphite: CalendarShade(
            print: Color(red: 0.2, green: 0.21, blue: 0.23),
            band: [Color(red: 0.27, green: 0.28, blue: 0.3), Color(red: 0.17, green: 0.18, blue: 0.2)],
            confetti: [0xB8433F, 0xE8B04A, 0x1F6F78, 0x8DB596, 0xF4CDBE]
        )
    ])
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

/// The head of a tear-off calendar, over the number of the day.
struct CalendarHead: View {
    let day: Date
    let shade: CalendarShade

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
            .background(LinearGradient(colors: shade.band, startPoint: .top, endPoint: .bottom))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5))
            Text(words(Date.FormatStyle(locale: Sheet.locale).day())).font(.system(size: 70, weight: .bold, design: .serif)).foregroundStyle(shade.print).padding(.vertical, -6)
        }
        .allowsHitTesting(false)
    }
}
