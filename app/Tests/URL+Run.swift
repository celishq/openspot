import Foundation

extension URL {
    func run(_ arguments: [String], environment: [String: String], input: String? = nil, in place: URL? = nil) throws -> (code: Int32, output: String, errors: String) {
        let process = Process()
        let stdin = Pipe()
        let out = Pipe()
        let errors = Pipe()
        process.executableURL = self
        process.arguments = arguments
        process.environment = environment
        if let place { process.currentDirectoryURL = place }
        if input != nil { process.standardInput = stdin }
        process.standardOutput = out
        process.standardError = errors
        try process.run()
        if let input {
            stdin.fileHandleForWriting.write(Data(input.utf8))
            try stdin.fileHandleForWriting.close()
        }
        let output = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let said = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, output, said)
    }
}
