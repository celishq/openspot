#!/usr/bin/env swift

// Openspot builds this file with the Swift files of `dictate/` and its Swift helper. One process serves the calls of
// Dictate while the sheet shows, while the menu bar shows Dictate, or while a dictation or the download of the speech
// model runs, and exits once none of those holds. A dictation and a download are each one call that stays open until
// it ends. A second press of the Dictate key finishes a dictation, and a second press of the card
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
var held: Call?
/// Whether nothing shows Dictate anymore.
var isAway = false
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
    let new = Past(id: "new-\(Int(Date().timeIntervalSince1970 * 1000))", text: Openspot.value(text), at: Date())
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
    guard let call = held else { return }
    held = nil
    Openspot.end(call)
    Openspot.frame(sheet(), for: nil)
    if isAway { quit() }
}

/// Stops the speech engine and exits.
func quit() {
    download?.pause()
    whisper.stop()
    exit(0)
}

/// Shows the share of the download on the card while its call runs, in a whole sheet whose root holds the share, so that
/// the card shows the call as running.
func show(_ share: Double, in call: Call) {
    Openspot.frame(sheet(downloading: share), for: call)
}

/// Shows a toast with `openspot notify`, then calls `done`.
func toast(_ text: String, then done: @escaping () -> Void = {}) {
    Tool.run(["openspot", "notify", text]) { _, _, _ in done() }
}

/// Downloads the model in a call that stays open until the model lands. The items come before the call's own output.
func fetch(in call: Call, saying words: String? = nil) {
    held = call
    download = Download(to: model, progress: { share in show(share, in: call) }) { end in
        download = nil
        switch end {
        case .landed: toast("Dictate is ready. Press your Dictate key to speak.", then: release)
        case .failed: toast("Openspot cannot download the speech model. Press Download again to go on from where it stopped.", then: release)
        case .wrongSize: toast("The speech model came in the wrong size, so Dictate removed it. Press Download to fetch it again.", then: release)
        case .stopped: release()
        }
    }
    Openspot.frame(sheet(), for: nil)
    show(download?.share ?? 0, in: call)
    if let words { toast(words) }
}

/// A press of the Dictate key, or Return on the card: starts a dictation in this call, or finishes the one that runs.
func dictate(_ call: Call) {
    if let dictation, dictation.phase != .idle {
        dictation.toggle()
        return answer(call)
    }
    guard Tool.path(of: "whisper-server") != nil else {
        return toast("Openspot cannot find the speech engine. Install it with `\(install)`.") { answer(call) }
    }
    guard FileManager.default.fileExists(atPath: model.path) else {
        guard let download else { return fetch(in: call, saying: "Dictate is downloading its speech model of 1.6 GB.") }
        return toast("Dictate is downloading its speech model: \(Int(download.share * 100))%.") { answer(call) }
    }
    if dictation == nil { dictation = Dictation(whisper: whisper, folder: data, heard: remember, ended: release) }
    held = call
    Openspot.start(call)
    dictation?.start()
}

/// Answers a call with one frame, or none, and ends it.
func answer(_ call: Call, _ frame: String? = nil) {
    if let frame { Openspot.frame(frame, for: call) }
    Openspot.end(call)
}

/// Copies a past text.
func copy(_ item: String, in call: Call) {
    guard let text = past.first(where: { $0.id == item })?.text else { return answer(call) }
    copy(text: text, saying: "Copied", in: call)
}

/// Copies a text, then shows the toast, or why the copy failed.
func copy(text: String, saying words: String, in call: Call) {
    Tool.run(["openspot", "clipboard", "copy"], input: Openspot.plain(text)) { code, _, fault in
        toast(code == 0 ? words : fault.trimmingCharacters(in: .whitespacesAndNewlines)) { answer(call) }
    }
}

/// Takes a past text out of the timeline.
func delete(_ item: String) {
    past.removeAll { $0.id == item }
    _ = Tool.output(of: ["openspot", "timeline", "forget", item])
}

func serve() {
    Openspot.calls { call in
        let row = call.value("input.openspot.item") ?? ""
        if let setting = call.value("setting.history") { keeps = setting != "false" }
        switch call.word {
        case "show":
            readPast()
            answer(call, sheet())
        case "dictate":
            dictate(call)
        case "press" where row == "whisper" && download == nil && !FileManager.default.fileExists(atPath: model.path):
            fetch(in: call)
        case "press" where row == "whisper" && download != nil:
            download?.stop()
            answer(call)
        case "press" where row == "engine":
            copy(text: install, saying: "Copied. Paste it in Terminal to install the speech engine.", in: call)
        case "press" where row != "whisper":
            copy(row, in: call)
        case "delete":
            delete(row)
            answer(call, sheet())
        case "serve":
            // Starts Whisper with no recording, as a recording does, for a test.
            whisper.start()
            answer(call)
        default:
            answer(call)
        }
    } stop: { id in
        guard id == held?.id else { return }
        if let download {
            download.stop()
        } else {
            dictation?.stop()
        }
    } event: { event in
        guard event.name == "openspot.panel.away" else { return }
        isAway = true
        if held == nil { quit() }
    } end: {
        quit()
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
