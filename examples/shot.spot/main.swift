#!/usr/bin/env swift

// Openspot builds this file with the Swift files of `shot/`. A press takes a picture with `openspot screen shot`, and
// its call stays open while the editor shows. Closing the editor copies the picture and ends the call; a second press of
// the card brings the editor to the front.
import AppKit

var editor: Editor?
var editing: String?

/// Runs `openspot` with these words, and hands back its status, its output and the last line of its errors.
func openspot(_ words: [String], then: @escaping (Int32, String, String) -> Void) {
    DispatchQueue.global().async {
        let done = openspot(words)
        let text = String(decoding: done.output, as: UTF8.self)
        let last = String(decoding: done.errors, as: UTF8.self).split(separator: "\n").last.map(String.init) ?? ""
        DispatchQueue.main.async { then(done.status, text, last) }
    }
}

/// Runs `openspot` with these words in this program's process group, hands it the bytes on its stdin, and gives back its
/// status, what it printed and its errors.
func openspot(_ words: [String], input: Data = Data()) -> (status: Int32, output: Data, errors: Data) {
    var ends: [[Int32]] = [[0, 0], [0, 0], [0, 0]]
    guard ends.indices.allSatisfy({ pipe(&ends[$0]) == 0 }) else { return (1, Data(), Data()) }
    var actions: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&actions)
    for (fd, end) in [ends[0][0], ends[1][1], ends[2][1]].enumerated() { posix_spawn_file_actions_adddup2(&actions, end, Int32(fd)) }
    for end in ends.joined() { posix_spawn_file_actions_addclose(&actions, end) }
    let arguments = (["openspot"] + words).map { strdup($0) } + [nil]
    var process: pid_t = 0
    let spawned = posix_spawnp(&process, "openspot", &actions, nil, arguments, environ)
    posix_spawn_file_actions_destroy(&actions)
    arguments.forEach { free($0) }
    [ends[0][0], ends[1][1], ends[2][1]].forEach { close($0) }
    let given = FileHandle(fileDescriptor: ends[0][1], closeOnDealloc: true)
    let printed = FileHandle(fileDescriptor: ends[1][0], closeOnDealloc: true)
    let failed = FileHandle(fileDescriptor: ends[2][0], closeOnDealloc: true)
    guard spawned == 0 else { return (127, Data(), Data("Openspot cannot run `openspot`.\n".utf8)) }
    var errors = Data()
    let reading = DispatchGroup()
    DispatchQueue.global().async(group: reading) { errors = failed.readDataToEndOfFile() }
    try? given.write(contentsOf: input)
    try? given.close()
    let output = printed.readDataToEndOfFile()
    reading.wait()
    var status: Int32 = 0
    waitpid(process, &status, 0)
    return (status & 0x7f == 0 ? (status >> 8) & 0xff : 128 + status & 0x7f, output, errors)
}

/// Shows a toast, then ends a call.
func end(_ call: String, saying text: String) {
    guard !text.isEmpty else { return Link.end(call) }
    openspot(["notify", text]) { _, _, _ in Link.end(call) }
}

/// Takes a picture and opens it in the editor, or ends the call when the person takes none or the call stopped.
func shoot(_ call: String) {
    editing = call
    openspot(["screen", "shot"]) { status, text, fault in
        guard editing == call else { return Link.end(call) }
        guard status == 0 else {
            editing = nil
            return end(call, saying: fault)
        }
        let path = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty else {
            editing = nil
            return Link.end(call)
        }
        let file = URL(fileURLWithPath: path)
        guard let picture = NSImage(contentsOf: file) else {
            editing = nil
            return end(call, saying: "Openspot cannot open \(file.lastPathComponent) to mark it.")
        }
        editor = Editor(picture: picture, file: file) {
            editor = nil
            editing = nil
            openspot(["clipboard", "copy", file.path]) { status, _, fault in
                end(call, saying: status == 0 ? "Copied the picture." : fault)
            }
        }
    }
}

Link.listen { call in
    Link.start(call.id)
    switch call.arguments.first {
    case "shoot":
        guard editing == nil else {
            editor?.front()
            return Link.end(call.id)
        }
        shoot(call.id)
    default: Link.end(call.id)
    }
} stop: { id in
    guard id == editing else { return }
    if let editor {
        // A frame for the call within two seconds keeps it open, so the editor and its marks stay.
        Link.start(id)
        return editor.front()
    }
    editing = nil
    Link.end(id)
} end: {
    exit(0)
}
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
