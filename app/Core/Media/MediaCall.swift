import Foundation

enum MediaCall: NounCall {
    case play(String)

    static let noun = CommandNoun("media", group: .build, verbs: [
        CommandVerb(
            "play", "<name>",
            "Plays the video that stdin holds, fragmented MP4 of H.264 or HEVC, or PNG or JPEG pictures one after another, as the live media <name>, which `spot.media(\"<name>\")` draws in a view of the spot. It reads stdin only while such a view shows, and ends with stdin or with the run.",
            rule: CallRule(flags: .readsInput)
        ) { words in
            words.rest.count == 1 ? Self.play(words.rest[0]) : nil
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        guard case .play(let name) = self else { return nil }
        guard let runs = context.runs, let spot = context.caller else {
            return { CommandAnswer(errors: "`openspot media` \(RunCall.runOnly)\n", code: 2) }
        }
        guard LiveMediaShelf.isLive(name) else {
            return { CommandAnswer(errors: "`\(name)` holds a dot or a slash. Name live media with a word, such as `live`.\n", code: 2) }
        }
        let media = runs.media
        let key = LiveMediaShelf.Key(spot: spot.id, name: name)
        let stdin = context.stdin
        return {
            guard let stream = media.open(key) else {
                return CommandAnswer(errors: "\(spot.name) already streams \(LiveMediaShelf.streamLimit) live media. End one first.\n", code: 1)
            }
            defer { media.close(stream) }
            while await stream.wanted() {
                guard let chunk = await stdin.next() else { break }
                do throws(LiveStream.Fault) {
                    try stream.take(chunk)
                } catch .tooLarge {
                    return CommandAnswer(errors: "A part of the stream is over \(LiveMediaShelf.frameLimit >> 20) MB, so Openspot cut the stream.\n", code: 1)
                } catch .codec(let codec?) {
                    return CommandAnswer(errors: "The stream's video is `\(codec)`. Openspot shows H.264 or HEVC.\n", code: 1)
                } catch .codec(nil) {
                    return CommandAnswer(errors: "The stream holds no video. Openspot shows H.264 or HEVC.\n", code: 1)
                } catch {
                    return CommandAnswer(errors: "The stream is not fragmented MP4, nor PNG or JPEG pictures one after another.\n", code: 1)
                }
            }
            return CommandAnswer()
        }
    }
}
