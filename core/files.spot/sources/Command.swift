import Foundation

/// A program that Files starts, such as `openspot` or `open`, found on the PATH, with a text on its stdin.
protocol Programs {
    /// Runs a program to its end, and gives back whether it succeeded.
    @discardableResult
    func run(_ program: String, _ arguments: [String], input: String?) -> Bool
}

/// Starts each program with Foundation's `Process` through `/usr/bin/env`, which finds it on the PATH. The program
/// inherits the environment, so `OPENSPOT_LINK` tells Openspot which spot asks.
struct Command: Programs {
    @discardableResult
    func run(_ program: String, _ arguments: [String], input: String?) -> Bool {
        Self.start(program, arguments, input: input).code == 0
    }

    /// What a program prints on stdout.
    static func output(of program: String, _ arguments: [String]) -> String {
        start(program, arguments, input: nil).output
    }

    private static func start(_ program: String, _ arguments: [String], input: String?) -> (code: Int32, output: String) {
        let process = Process()
        let given = Pipe()
        let said = Pipe()
        let done = DispatchSemaphore(value: 0)
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [program] + arguments
        process.standardInput = given
        process.standardOutput = said
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { _ in done.signal() }
        guard (try? process.run()) != nil else { return (1, "") }
        if let input { try? given.fileHandleForWriting.write(contentsOf: Data(input.utf8)) }
        try? given.fileHandleForWriting.close()
        let output = said.fileHandleForReading.readDataToEndOfFile()
        done.wait()
        return (process.terminationStatus, String(decoding: output, as: UTF8.self))
    }
}
