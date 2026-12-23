import Foundation

public enum ScreenCall: NounCall {
    case sources
    case shot(ScreenCapture)
    case recordStart(ScreenCapture)
    case recordStop
    case recordStatus

    private static let recording = "used a screen recording"

    static let noun = CommandNoun("screen", guide: "screen-capture", verbs: [
        CommandVerb("sources", "", rule: CallRule(use: .screen, used: "listed the screens and windows")) { $0.none ? Self.sources : nil },
        CommandVerb(
            "shot", "[source] [--cursor] [--format png|jpg|heic] [file | -]",
            rule: CallRule(use: .screen, used: "took a screenshot", inShow: .captures, flags: .events, needs: [.screen])
        ) { words in
            ScreenCapture(words: words.rest, records: false).map(Self.shot)
        },
        CommandVerb(
            "record start", "[source] [input]... [--cursor] [--events <file>] [file | -]",
            rule: CallRule(use: .record, used: recording, inShow: .captures, flags: .events, needs: [.screen], mayNeed: [.camera, .microphone, .input])
        ) { words in
            ScreenCapture(words: words.rest, records: true).map(Self.recordStart)
        },
        CommandVerb("record stop", "", rule: CallRule(use: .record, used: recording, inShow: .captures, flags: .events)) { $0.none ? Self.recordStop : nil },
        CommandVerb("record status", "", rule: CallRule(use: .record, used: recording, flags: .events)) { $0.none ? Self.recordStatus : nil }
    ])
}
