import CoreGraphics
import Foundation
import ImageIO

extension TimelineReel {
    private static let sampleCopies: [(value: String, app: String, hoursAgo: Double)] = [
        ("Rua Augusta 24, 1100-053 Lisboa", "Mail", 0.2), ("#3A7BF2", "Figma", 0.6), ("git rebase -i main", "Terminal", 1.1),
        ("https://developer.apple.com/documentation/swiftui", "Safari", 1.8), ("Ship the timeline window on Friday", "Notes", 3),
        ("func step(by steps: Int)", "Xcode", 4.5), ("sk_" + "live_4eC39HqLyjWDarjtT1zdp7dc", "Terminal", 0.4), ("Table for 4 at 8 pm", "Messages", 9),
        ("https://www.figma.com/file/timeline", "Safari", 22), ("Quarterly plan, draft 3", "Notes", 27), ("#F25C3A", "Figma", 30),
        ("swift test --filter TimelineReel", "Terminal", 49), ("Lisbon flight AP 1234", "Mail", 52), ("The record list stays flat", "Notes", 75),
        ("https://news.ycombinator.com", "Safari", 98), ("let lanes = byApp.keys.sorted()", "Xcode", 120), ("Invoice 2026-114", "Mail", 140),
        ("The Timeline keeps each copy with the app it came from and, when you allow it, a picture of the window you copied from. Copies stay on this Mac, encrypted with a key in your Keychain, and the Timeline locks after a quiet spell, so it asks for Touch ID before it shows them again. A secret, such as a key or a card number, is masked, left out of search and deleted after an hour.", "Notes", 5.5)
    ]

    private static let sampleIcons = [
        "Mail": "/System/Applications/Mail.app", "Terminal": "/System/Applications/Utilities/Terminal.app", "Safari": "/Applications/Safari.app",
        "Notes": "/System/Applications/Notes.app", "Messages": "/System/Applications/Messages.app", "Xcode": "/Applications/Xcode.app", "Figma": "/Applications/Figma.app"
    ]
    private static let sampleNotes: [(value: String, spot: String, hoursAgo: Double)] = [
        ("Call the bank before 17:00", "reminders", 2.4), ("Uma mesa para quatro às oito, por favor.", "translate", 6)
    ]

    public static func sample(in folder: URL, at now: Date) -> TimelineReel {
        let timeline = Timeline(folder: folder, lockAfter: nil)
        for copy in sampleCopies {
            var draft = Timeline.Draft(kind: copy.value.hasPrefix("https://") ? .url : .text, values: [copy.value], app: copy.app)
            draft.icon = sampleIcons[copy.app]
            if copy.app == "Figma" || copy.app == "Safari" { draft.picture = samplePicture(copy.app == "Safari") }
            _ = try? timeline.add(draft, of: "clipboard-history", at: now.addingTimeInterval(-copy.hoursAgo * 3600))
        }
        let shot = folder.appendingPathComponent("Screenshot.png")
        if let data = samplePicture(true) { try? data.write(to: shot) }
        _ = try? timeline.add(Timeline.Draft(kind: .text, values: ["The weather service answered 401: the API key in Settings is missing or wrong."], title: "Weather failed", icon: "exclamationmark.triangle.fill", tags: [Timeline.failureTag]), of: "weather", at: now.addingTimeInterval(-0.01 * 3600))
        _ = try? timeline.add(Timeline.Draft(kind: .file, values: [shot.path], app: "Finder", icon: "/System/Library/CoreServices/Finder.app"), of: "clipboard-history", at: now.addingTimeInterval(-0.05 * 3600))
        _ = try? timeline.add(Timeline.Draft(kind: .file, values: ["/System/Applications/Notes.app", "/System/Applications/Mail.app"], app: "Finder", icon: "/System/Library/CoreServices/Finder.app"), of: "clipboard-history", at: now.addingTimeInterval(-12 * 3600))
        for note in sampleNotes {
            _ = try? timeline.add(Timeline.Draft(kind: .text, values: [note.value]), of: note.spot, at: now.addingTimeInterval(-note.hoursAgo * 3600))
        }
        return TimelineReel(timeline: timeline, clock: RunClock(now: { now }), allows: { _ in true }, unlocked: {})
    }

    private static func samplePicture(_ isLight: Bool) -> Data? {
        let (width, height) = (1280, 800)
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let shade: CGFloat = isLight ? 0.95 : 0.16
        context.setFillColor(CGColor(red: shade, green: shade, blue: shade + 0.02, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(CGColor(red: 0.23, green: 0.48, blue: 0.95, alpha: 1))
        context.fill(CGRect(x: 0, y: height - 56, width: width, height: 56))
        context.setFillColor(CGColor(red: shade - 0.08, green: shade - 0.08, blue: shade - 0.06, alpha: 1))
        for line in 0..<9 { context.fill(CGRect(x: 80, y: height - 140 - line * 64, width: line % 3 == 2 ? 640 : 1040, height: 28)) }
        guard let image = context.makeImage() else { return nil }
        let data = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(target, image, nil)
        return CGImageDestinationFinalize(target) ? data as Data : nil
    }
}
