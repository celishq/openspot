#!/usr/bin/env swift

// Openspot builds this file with the Swift files of `dictate/`, and keeps one process while the sheet shows, while the
// menu bar shows Dictate, or while a dictation or the download of the speech model runs. Each of those two is one call
// that stays open until it ends. A second press of the Dictate key finishes a dictation, and a second press of the card
// or of the download item stops it. The texts stay in the timeline, and the model and the place of the pill in the
// data folder.
//
// The speech model loads with the first dictation and stays loaded only while the process runs. Put Dictate in the menu
// bar to keep it loaded, so that each dictation starts at once.
import AppKit

let data = URL(fileURLWithPath: ProcessInfo.processInfo.environment["OPENSPOT_DATA"] ?? FileManager.default.currentDirectoryPath)
let model = data.appendingPathComponent("ggml-large-v3-turbo.bin")
let whisper = Whisper(model: model.path)
/// The command that installs the speech engine.
let install = "brew install whisper-cpp"
var dictation: Dictation?
var download: Download?
/// The call that holds the dictation or the download that runs.
var held: String?
/// The last texts that the timeline holds, newest first.
var past: [Past] = []
/// Whether Keep history is on, as the newest call said.
var keeps = true

/// Reads the last texts from the timeline.
func readPast() {
    if let listed = Tool.output(of: ["openspot", "timeline", "list", "--limit", String(Past.limit)]) { past = Past.entries(in: listed) }
}

/// Keeps a text that the person dictated in the timeline, and shows it at the top of the sheet at once.
func remember(_ text: String) {
    guard keeps else { return }
    let new = Past(id: "new-\(Int(Date().timeIntervalSince1970 * 1000))", text: Link.value(text), at: Date())
    past = Array(([new] + past).prefix(Past.limit))
    Tool.run(["openspot", "timeline", "add", "text=\(text)"]) { code, id, _ in
        let kept = id.trimmingCharacters(in: .whitespacesAndNewlines)
        guard code == 0, !kept.isEmpty, let index = past.firstIndex(where: { $0.id == new.id }) else { return }
        past[index] = Past(id: kept, text: new.text, at: new.at)
    }
}

/// How long ago a time was, such as `5 min ago` or `3 Nov`.
func age(_ date: Date) -> String {
    let seconds = Int(Date().timeIntervalSince(date))
    if seconds < 60 { return "Just now" }
    if seconds < 3600 { return "\(seconds / 60) min ago" }
    if seconds < 86400 { return "\(seconds / 3600) h ago" }
    let format = DateFormatter()
    format.locale = Locale(identifier: "en_US_POSIX")
    format.dateFormat = "d MMM"
    return format.string(from: date)
}

func percent(_ share: Double) -> String {
    "\(Int(share * 100))% of 1.6 GB"
}

/// The whole sheet: its root, with the share of a download when it names one, the download of the model while it is
/// missing, then the past texts.
func sheet(downloading share: Double? = nil) -> String {
    var root = ["frame="]
    if let share {
        root.append("progress=\(String(format: "%.3f", share))\ntitle=Downloading speech model\ndetail=\(percent(share))")
    }
    var blocks = past.isEmpty ? ["box=items\nrole=list"] : []
    let place = past.isEmpty ? "parent=items\n" : ""
    if Tool.path(of: "whisper-server") == nil {
        blocks.append("item=engine\n\(place)title=Install speech engine\ndetail=\(install)\nicon=terminal\nclose=false\nhides=delete\npin=top\n\nbutton=press\nparent=engine\ntitle=Copy")
    }
    if !FileManager.default.fileExists(atPath: model.path) {
        if let download {
            blocks.append("item=whisper\n\(place)title=Downloading speech model\ndetail=\(percent(download.share))\nicon=arrow.down.circle\nclose=false\nhides=delete\npin=top\n\nbutton=press\nparent=whisper\ntitle=Stop")
        } else {
            blocks.append("item=whisper\n\(place)title=Download speech model\ndetail=1.6 GB\nicon=arrow.down.circle\nclose=false\nhides=delete\npin=top\n\nbutton=press\nparent=whisper\ntitle=Download")
        }
    }
    if past.isEmpty {
        root.append("class=gap-inner")
    } else {
        blocks.append("button=press\ntitle=Copy")
        blocks.append("button=delete\ntitle=Delete\nshortcut=cmd+backspace\nclose=false")
        blocks += past.map { "item=\($0.id)\ntitle=\($0.text)\ndetail=\(age($0.at))" }
    }
    return ([root.joined(separator: "\n")] + blocks).joined(separator: "\n\n")
}

/// Ends the held call and shows the items that it changed.
func release() {
    guard let id = held else { return }
    held = nil
    Link.end(id)
    Link.frame(sheet())
}

/// Shows the share of the download on the card while its call runs, in a whole sheet whose root holds the share, so that
/// the card shows the call as running.
func show(_ share: Double, in id: String) {
    Link.start(id)
    Link.frame(sheet(downloading: share))
}

/// Shows a toast with `openspot notify`, then calls `done`.
func toast(_ text: String, then done: @escaping () -> Void = {}) {
    Tool.run(["openspot", "notify", text]) { _, _, _ in done() }
}

/// Downloads the model in a call that stays open until the model lands. The items come before the call's own output.
func fetch(in id: String, saying words: String? = nil) {
    held = id
    download = Download(to: model, progress: { share in show(share, in: id) }) { end in
        download = nil
        Link.start(id)
        switch end {
        case .landed: toast("Dictate is ready. Press your Dictate key to speak.", then: release)
        case .failed: toast("Openspot cannot download the speech model. Press Download again to go on from where it stopped.", then: release)
        case .wrongSize: toast("The speech model came in the wrong size, so Dictate removed it. Press Download to fetch it again.", then: release)
        case .stopped: release()
        }
    }
    Link.frame(sheet())
    show(download?.share ?? 0, in: id)
    if let words { toast(words) }
}

/// A press of the Dictate key, or Return on the card: starts a dictation in this call, or finishes the one that runs.
func dictate(_ id: String) {
    if let dictation, dictation.phase != .idle {
        dictation.toggle()
        return answer(id)
    }
    guard Tool.path(of: "whisper-server") != nil else {
        return toast("Openspot cannot find the speech engine. Install it with `\(install)`.") { answer(id) }
    }
    guard FileManager.default.fileExists(atPath: model.path) else {
        guard let download else { return fetch(in: id, saying: "Dictate is downloading its speech model of 1.6 GB.") }
        return toast("Dictate is downloading its speech model: \(Int(download.share * 100))%.") { answer(id) }
    }
    if dictation == nil { dictation = Dictation(whisper: whisper, folder: data, heard: remember, ended: release) }
    held = id
    Link.start(id)
    dictation?.start()
}

/// Answers a call with one frame, or none, and ends it.
func answer(_ id: String, _ frame: String? = nil) {
    Link.start(id)
    if let frame { Link.frame(frame) }
    Link.end(id)
}

/// Copies a past text.
func copy(_ item: String, in id: String) {
    guard let text = past.first(where: { $0.id == item })?.text else { return answer(id) }
    copy(text: text, saying: "Copied", in: id)
}

/// Copies a text, then shows the toast, or why the copy failed.
func copy(text: String, saying words: String, in id: String) {
    Tool.run(["openspot", "clipboard", "copy"], input: Link.plain(text)) { code, _, fault in
        toast(code == 0 ? words : fault.trimmingCharacters(in: .whitespacesAndNewlines)) { answer(id) }
    }
}

/// Takes a past text out of the timeline.
func delete(_ item: String) {
    past.removeAll { $0.id == item }
    _ = Tool.output(of: ["openspot", "timeline", "forget", item])
}

func serve() {
    Link.listen { call in
        let row = call.value("input.openspot.item") ?? ""
        if let setting = call.value("setting.history") { keeps = setting != "false" }
        switch call.arguments.first {
        case "show":
            readPast()
            answer(call.id, sheet())
        case "dictate":
            dictate(call.id)
        case "press" where row == "whisper" && download == nil && !FileManager.default.fileExists(atPath: model.path):
            fetch(in: call.id)
        case "press" where row == "whisper" && download != nil:
            download?.stop()
            answer(call.id)
        case "press" where row == "engine":
            copy(text: install, saying: "Copied. Paste it in Terminal to install the speech engine.", in: call.id)
        case "press" where row != "whisper":
            copy(row, in: call.id)
        case "delete":
            delete(row)
            answer(call.id, sheet())
        case "serve":
            // Starts Whisper with no recording, as a recording does, for a test.
            whisper.start()
            answer(call.id)
        default:
            answer(call.id)
        }
    } stop: { id in
        guard id == held else { return }
        if let download {
            download.stop()
        } else {
            dictation?.stop()
        }
    } end: {
        download?.pause()
        whisper.stop()
        exit(0)
    }
    NSApplication.shared.setActivationPolicy(.accessory)
    NSApplication.shared.run()
}

let arguments = CommandLine.arguments
switch arguments.dropFirst().first {
case "clean":
    let input = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
    print(Transcript(whisper: input).text)
case "place":
    guard arguments.count == 5, let x = Double(arguments[3]), let y = Double(arguments[4]) else { exit(2) }
    let area = CGRect(x: 0, y: 0, width: 1000, height: 700)
    let kept = PillPlace(text: arguments[2]) ?? .standard
    let dropped = PillPlace(pointer: CGPoint(x: x, y: y), in: area)
    func words(_ frame: CGRect) -> String { "\(Int(frame.minX)) \(Int(frame.minY)) \(Int(frame.width)) \(Int(frame.height))" }
    print("\(kept.text) \(words(kept.frame(long: 150, short: 32, in: area))) | \(dropped.text) \(words(dropped.frame(long: 150, short: 32, in: area)))")
case "pull":
    // A press at the first point, then a move to each next one: where the pill lands, or `click` when it stays.
    let numbers = arguments.dropFirst(3).compactMap(Double.init)
    let points = stride(from: 0, to: numbers.count - 1, by: 2).map { CGPoint(x: numbers[$0], y: numbers[$0 + 1]) }
    guard arguments.count > 4, let start = points.first else { exit(2) }
    let area = CGRect(x: 0, y: 0, width: 1000, height: 700)
    let kept = PillPlace(text: arguments[2]) ?? .standard
    let frame = kept.frame(long: 150, short: 32, in: area)
    var press = PillPress(start: start)
    var place: PillPlace?
    for point in points.dropFirst() {
        guard let grip = press.move(to: point, middle: CGPoint(x: frame.midX, y: frame.midY)) else { continue }
        place = PillPlace(pointer: point, grip: grip, in: area)
    }
    print(place?.text ?? "click")
case "end":
    let numbers = arguments.dropFirst(2).compactMap(Double.init)
    guard numbers.count == 4 else { exit(2) }
    print(PillEnd(at: CGPoint(x: numbers[2], y: numbers[3]), in: CGSize(width: numbers[0], height: numbers[1]))?.rawValue ?? "")
case "wave":
    let samples = arguments.dropFirst(2).compactMap(Float.init)
    FileHandle.standardOutput.write(Wave(samples: samples, rate: Recording.rate).data)
case "paste":
    guard arguments.count == 4 else { exit(2) }
    Dictation.paste(arguments[3], on: NSPasteboard(name: .init(arguments[2]))) { fault in
        print(fault ?? "")
        exit(0)
    }
    dispatchMain()
case "key":
    print(Dictation.label(of: arguments.count > 2 ? arguments[2] : "") ?? "")
case "preview":
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let pill = Pill(folder: data, discard: { exit(0) }, finish: { exit(0) })
    pill.key = "⌥"
    var phase = 0.0
    let voice = Timer(timeInterval: 1 / 30, repeats: true) { _ in
        phase += 1 / 30
        pill.bars.take(Float(max(0, 0.55 + 0.35 * sin(phase * 5.3) * sin(phase * 1.7))))
    }
    RunLoop.main.add(voice, forMode: .common)
    func round() {
        pill.record()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            pill.offerUndo(for: 5) {}
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) {
            pill.record()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 7) {
            pill.work()
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                pill.hide()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { round() }
            }
        }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { round() }
    print("Previewing the pill. Click ✕ or ✓, or press Control-C, to stop.")
    app.run()
default:
    serve()
}
