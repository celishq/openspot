import AppKit
import SwiftUI

/// The red head of a tear-off calendar, over the number of the day.
struct CalendarHead: View {
    let day: Date

    private func words(_ format: Date.FormatStyle) -> String { day.formatted(format) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Circle().fill(.black.opacity(0.35)).frame(width: 8, height: 8)
                Spacer()
                Text(words(Date.FormatStyle(locale: Note.locale).month(.wide)).uppercased()).font(.custom("Georgia-Bold", size: 12)).tracking(2.5).foregroundStyle(.white)
                Spacer()
                Circle().fill(.black.opacity(0.35)).frame(width: 8, height: 8)
            }
            .padding(.horizontal, 60)
            .frame(height: 38)
            .background(LinearGradient(colors: [Color(red: 0.86, green: 0.2, blue: 0.16), Color(red: 0.76, green: 0.13, blue: 0.11)], startPoint: .top, endPoint: .bottom))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5))
            Text(words(Date.FormatStyle(locale: Note.locale).day())).font(.system(size: 70, weight: .bold, design: .serif)).foregroundStyle(Color(red: 0.8, green: 0.16, blue: 0.13)).padding(.vertical, -6)
        }
        .allowsHitTesting(false)
    }
}

/// How much is done, as the meters of the panel show it.
struct Meter: View {
    let done: Int
    let of: Int
    let ink: Color

    var body: some View {
        HStack(spacing: 10) {
            GeometryReader { place in
                Capsule().fill(ink.opacity(0.2)).overlay(alignment: .leading) {
                    Capsule().fill(ink).frame(width: of == 0 ? 0 : place.size.width * CGFloat(done) / CGFloat(of))
                }
            }
            .frame(height: 4)
            Text("\(done)/\(of)").font(.system(size: 13, weight: .semibold)).monospacedDigit().foregroundStyle(ink)
        }
        .allowsHitTesting(false)
    }
}
