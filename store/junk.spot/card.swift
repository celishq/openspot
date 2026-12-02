import SwiftUI

/// The Junk card at each size and in each state: what there is to free and which caches hold it, the progress of a scan
/// or a removal, a check when nothing is left, or Not measured before the first measure.
struct SpotView: View {
    let spot: SpotInput

    private var state: String { spot["state"] ?? "busy" }
    private var progress: Double { min(1, max(0, Double(spot["progress"] ?? "") ?? 0)) }

    /// Each cache the card shows, biggest first: its name, its size in KB, its size in words, its short size and its SF Symbol.
    private var caches: [(name: String, kb: Double, size: String, short: String, icon: String)] {
        spot.all("cache").map { $0.components(separatedBy: "|") }.filter { $0.count == 5 }.map { ($0[0], Double($0[1]) ?? 0, $0[2], $0[3], $0[4]) }
    }

    private var shape: SpotCard {
        if let card = spot.card { return card }
        if spot.size.width < 100 { return .small }
        if spot.size.height < 100 { return spot.size.width < 200 ? .wide : .strip }
        return spot.size.width < 200 ? .square : .large
    }

    private var isWorking: Bool { state == "scanning" || state == "removing" }

    private var tint: Color {
        switch state {
        case "clean": spot.theme.color.good
        case "removing": spot.theme.color.warn
        default: spot.accent
        }
    }

    var body: some View {
        Group {
            switch shape {
            case .small: dial(side: spot.size.height)
            case .wide, .strip:
                HStack(spacing: 10) {
                    dial(side: spot.size.height)
                    if shape == .strip, state != "clean" {
                        VStack(alignment: .leading, spacing: 5) {
                            headline
                            meter
                        }
                    } else {
                        headline
                    }
                    Spacer(minLength: 0)
                }
            case .square, .large:
                if state == "clean" {
                    VStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 30)).foregroundStyle(tint)
                        Text("All clean").font(spot.theme.font.title).foregroundStyle(spot.ink)
                        Text(spot["when"] ?? "").font(spot.theme.font.detail).foregroundStyle(spot.ink.opacity(spot.secondary))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        headline
                        meter
                        list
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .padding(.horizontal, 1)
        .frame(width: spot.size.width, height: spot.size.height, alignment: .leading)
    }

    /// The ring: the share of each cache when there is junk, the progress while it works, a full ring when clean, and the bare track before the first measure.
    private func dial(side: CGFloat) -> some View {
        let line = max(4, side * 0.1)
        return ZStack {
            Circle().stroke(spot.ink.opacity(spot.theme.color.track), lineWidth: line)
            if state == "new" {
                EmptyView()
            } else if state == "busy" {
                ForEach(Array(segments.enumerated()), id: \.offset) { index, part in
                    Circle()
                        .trim(from: part.from, to: max(part.from, part.to - 0.012))
                        .stroke(shade(index), style: StrokeStyle(lineWidth: line, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                }
            } else {
                Circle()
                    .trim(from: 0, to: state == "clean" ? 1 : max(0.02, progress))
                    .stroke(tint, style: StrokeStyle(lineWidth: line, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            center(side: side - line * 2)
        }
        .frame(width: side - line, height: side - line)
        .frame(width: side, height: side)
    }

    @ViewBuilder
    private func center(side: CGFloat) -> some View {
        switch state {
        case "clean":
            Image(systemName: "checkmark").font(.system(size: side * 0.42, weight: .bold)).foregroundStyle(tint)
        case "new":
            Text("–").font(.system(size: side * 0.3, weight: .semibold)).foregroundStyle(spot.ink.opacity(spot.secondary))
        case "scanning", "removing":
            Text("\(Int(progress * 100))%").font(.system(size: side * 0.3, weight: .semibold)).monospacedDigit().foregroundStyle(spot.ink)
        default:
            Text(spot["short"] ?? "").font(.system(size: side * 0.3, weight: .semibold)).monospacedDigit().foregroundStyle(spot.ink)
        }
    }

    /// Where each cache's arc starts and ends on the ring, as a share of the junk the card shows.
    private var segments: [(from: Double, to: Double)] {
        let sum = caches.reduce(0) { $0 + $1.kb }
        guard sum > 0 else { return [] }
        var start = 0.0
        return caches.map { cache in
            defer { start += cache.kb / sum }
            return (start, start + cache.kb / sum)
        }
    }

    private func shade(_ index: Int) -> Color {
        spot.accent.opacity([1, 0.68, 0.45, 0.28][min(index, 3)])
    }

    private var headline: some View {
        let title: String = switch state {
        case "clean": "All clean"
        case "new": "Not measured"
        case "scanning": shape == .wide ? "Scanning" : "Scanning \(Int(progress * 100))%"
        case "removing": "Removing"
        default: spot["total"] ?? ""
        }
        let detail: String? = switch state {
        case "new": shape == .wide ? nil : "Open to measure"
        case "scanning": shape == .wide ? nil : spot["now"]
        case "removing": shape == .wide ? nil : shape == .large ? "\(spot["now"] ?? "") · \(spot["step"] ?? "")" : spot["now"]
        case "clean": shape == .wide ? spot["ago"] : spot["when"]
        default: shape == .large ? "to free · \(spot["when"]?.lowercased() ?? "")" : "to free"
        }
        return VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font((shape == .wide && state != "busy" ? spot.theme.font.detail : spot.theme.font.title).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(spot.ink)
                .lineLimit(1)
            if let detail {
                Text(detail)
                    .font(spot.theme.font.detail)
                    .foregroundStyle(spot.ink.opacity(spot.secondary))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    /// One bar: each cache's share when there is junk, the progress while it works, and nothing when clean or before the first measure.
    @ViewBuilder
    private var meter: some View {
        if state != "clean", state != "new" {
            GeometryReader { box in
                HStack(spacing: 2) {
                    if state == "busy" {
                        ForEach(Array(segments.enumerated()), id: \.offset) { index, part in
                            Capsule().fill(shade(index)).frame(width: max(2, (box.size.width - CGFloat(segments.count - 1) * 2) * (part.to - part.from)))
                        }
                    } else {
                        ZStack(alignment: .leading) {
                            Capsule().fill(spot.ink.opacity(spot.theme.color.track))
                            Capsule().fill(tint).frame(width: max(6, box.size.width * progress))
                        }
                    }
                }
            }
            .frame(height: 5)
        }
    }

    /// The caches, each with its colour on the ring and the bar, or the line under a check when nothing is left.
    @ViewBuilder
    private var list: some View {
        if state == "new" {
            EmptyView()
        } else if state == "clean" {
            Text(spot["step"] ?? "")
                .font(spot.theme.font.detail)
                .foregroundStyle(spot.ink.opacity(spot.secondary))
                .lineLimit(2)
        } else {
            VStack(spacing: 2) {
                ForEach(Array(caches.prefix(3).enumerated()), id: \.offset) { index, cache in
                    HStack(spacing: 6) {
                        if shape == .large {
                            Image(systemName: cache.icon).frame(width: 16).foregroundStyle(shade(index))
                        } else {
                            Circle().fill(shade(index)).frame(width: 6, height: 6)
                        }
                        Text(cache.name).foregroundStyle(spot.ink).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(shape == .large ? cache.size : cache.short).monospacedDigit().foregroundStyle(spot.ink.opacity(spot.secondary)).fixedSize()
                    }
                    .font(spot.theme.font.detail)
                    .opacity(isWorking ? 0.5 : 1)
                }
            }
        }
    }
}
