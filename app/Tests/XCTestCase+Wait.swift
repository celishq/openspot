import XCTest

extension XCTestCase {
    @nonobjc func wait(_ fact: @autoclosure () -> String, seconds: Double = 30, isolation: isolated (any Actor)? = #isolation, until holds: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async throws {
        try await Self.wait(fact(), seconds: seconds, isolation: isolation, until: holds, file: file, line: line)
    }

    @nonobjc static func wait(_ fact: @autoclosure () -> String, seconds: Double = 30, isolation: isolated (any Actor)? = #isolation, until holds: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async throws {
        let end = ContinuousClock.now + .seconds(seconds)
        while !holds() {
            guard ContinuousClock.now < end else { return XCTFail("waited for \(fact())", file: file, line: line) }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    @nonobjc func wait(_ fact: @autoclosure () -> String, seconds: Double = 30, isolation: isolated (any Actor)? = #isolation, asking holds: () async throws -> Bool, file: StaticString = #filePath, line: UInt = #line) async throws {
        let end = ContinuousClock.now + .seconds(seconds)
        while try await !holds() {
            guard ContinuousClock.now < end else { return XCTFail("waited for \(fact())", file: file, line: line) }
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}
