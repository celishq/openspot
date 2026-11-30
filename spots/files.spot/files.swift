#!/usr/bin/env swift
import Foundation

// Openspot builds this file with the Swift files of `files/`, and runs it once for each event and each press.
let environment = ProcessInfo.processInfo.environment
guard let data = environment["OPENSPOT_DATA"] else {
    FileHandle.standardError.write(Data("Files runs inside Openspot, which gives it a folder for what it keeps.\n".utf8))
    exit(2)
}
let input = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
let files = Files(
    disk: MacDisk(),
    index: Spotlight(),
    programs: Command(),
    home: environment["HOME"] ?? NSHomeDirectory(),
    data: data,
    now: Date(),
    capture: { UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: $0) }
)
print(files.answer(Call(word: CommandLine.arguments.dropFirst().first ?? "", text: input)), terminator: "")
