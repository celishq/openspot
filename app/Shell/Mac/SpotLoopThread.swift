import Foundation

final class SpotLoopThread: Thread, @unchecked Sendable {
    private final class Work: NSObject {
        let run: @Sendable () -> Void

        init(_ run: @escaping @Sendable () -> Void) {
            self.run = run
        }
    }

    init(name: String) {
        super.init()
        self.name = name
        qualityOfService = .utility
    }

    override func main() {
        RunLoop.current.add(NSMachPort(), forMode: .default)
        while !isCancelled {
            autoreleasepool { _ = RunLoop.current.run(mode: .default, before: .distantFuture) }
        }
    }

    func add(_ run: @escaping @Sendable () -> Void) {
        perform(#selector(take), on: self, with: Work(run), waitUntilDone: false)
    }

    @objc
    private func take(_ work: NSObject) {
        (work as? Work)?.run()
    }
}
