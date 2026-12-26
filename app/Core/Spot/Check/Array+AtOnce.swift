import Foundation

extension Array where Element: Sendable {
    func answers<Answer: Sendable>(atOnce width: Int = ProcessInfo.processInfo.activeProcessorCount, _ work: @escaping @Sendable (Element) async -> Answer) async -> [Answer?] {
        await withTaskGroup(of: (Int, Answer).self) { group in
            var answers = [Answer?](repeating: nil, count: count)
            var next = 0
            func start() {
                guard next < count, !Task.isCancelled else { return }
                let (index, item) = (next, self[next])
                group.addTask { (index, await work(item)) }
                next += 1
            }
            for _ in 0..<Swift.max(1, width) { start() }
            while let (index, answer) = await group.next() {
                answers[index] = answer
                start()
            }
            return answers
        }
    }
}
