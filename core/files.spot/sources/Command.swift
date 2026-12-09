import Foundation

/// A program that Files starts, such as `openspot` or `open`, found on the PATH, with a text on its stdin.
protocol Programs {
    /// Runs a program to its end, and gives back whether it succeeded.
    @discardableResult
    func run(_ program: String, _ arguments: [String], input: String?) -> Bool
}

/// Starts each program with Foundation's `Process`.
struct Command: Programs {
    @discardableResult
    func run(_ program: String, _ arguments: [String], input: String?) -> Bool {
        Self.spawn(program, arguments, input: input).code == 0
    }

    /// What a program prints on stdout.
    static func output(of program: String, _ arguments: [String]) -> String {
        spawn(program, arguments, input: nil).output
    }

    private static func spawn(_ program: String, _ arguments: [String], input: String?) -> (code: Int32, output: String) {
        let process = Process()
        let given = Pipe()
        let said = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [program] + arguments
        process.standardInput = given
        process.standardOutput = said
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return (1, "") }
        if let input { given.fileHandleForWriting.write(Data(input.utf8)) }
        try? given.fileHandleForWriting.close()
        let output = said.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: output, as: UTF8.self))
    }
}
