import Foundation
import OpenspotCore
import Vision

enum SpotPictureLabels {
    private static let least: Float = 0.02
    private static let limit: TimeInterval = 20

    static func read(_ picture: URL) async -> [String: Double] {
        guard let program = Bundle.main.executableURL else { return [:] }
        let process = ScriptProcess(url: program, arguments: ["helper", "labels", picture.path], limit: limit)
        var text = ""
        do {
            for try await part in process.start() { text += part }
        } catch {
            return [:]
        }
        return Dictionary(text.split(separator: "\n").compactMap { line in
            let words = line.split(separator: " ")
            return words.count == 2 ? Double(words[1]).map { (String(words[0]), $0) } : nil
        }, uniquingKeysWith: max)
    }

    static func serve(_ path: String) -> Never {
        let request = VNClassifyImageRequest()
        try? VNImageRequestHandler(url: URL(fileURLWithPath: path)).perform([request])
        for label in request.results ?? [] where label.confidence > least {
            print(label.identifier, label.confidence)
        }
        exit(0)
    }
}
