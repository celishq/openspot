import Foundation
import OpenspotCore
import Vision

struct SpotImages: MacImages {
    static let capability = Capability(name: "images", limit: 120)

    private struct Request: Codable {
        let ask: String
        let image: Data
    }

    private struct Answer: Codable {
        var lines: [String] = []
        var codes: [[String]] = []
        var failure: String?
    }

    private static let unreadable = "Openspot cannot find a picture in what it was given. Give it a PNG, JPEG, HEIC or TIFF."

    func text(in image: Data) async throws -> [String] {
        try await Self.ask(Request(ask: "text", image: image)).lines
    }

    func codes(in image: Data) async throws -> [ImageCode] {
        try await Self.ask(Request(ask: "codes", image: image)).codes.compactMap { pair in
            pair.count == 2 ? ImageCode(code: pair[0], kind: pair[1]) : nil
        }
    }

    private static func ask(_ request: Request) async throws -> Answer {
        let answer = try await SpotBlocking.run {
            try JSONDecoder().decode(Answer.self, from: try capability.call(try JSONEncoder().encode(request)))
        }
        if let failure = answer.failure { throw SpotError.fault(failure) }
        return answer
    }

    static func serve() -> Never {
        capability.serve { data in
            guard let request = try? JSONDecoder().decode(Request.self, from: data) else {
                return encoded(Answer(failure: unreadable))
            }
            do {
                return encoded(request.ask == "codes" ? try await codes(of: request.image) : try await text(of: request.image))
            } catch VisionError.invalidImage {
                return encoded(Answer(failure: unreadable))
            } catch {
                return encoded(Answer(failure: "Openspot cannot read the picture: \(error.localizedDescription)"))
            }
        }
    }

    private static func text(of image: Data) async throws -> Answer {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.automaticallyDetectsLanguage = true
        let found = try await request.perform(on: image)
        return Answer(lines: found.compactMap { $0.topCandidates(1).first?.string })
    }

    private static func codes(of image: Data) async throws -> Answer {
        let found = try await DetectBarcodesRequest().perform(on: image)
        return Answer(codes: found.compactMap { code in code.payloadString.map { [$0, String(describing: code.symbology)] } })
    }

    private static func encoded(_ answer: Answer) -> Data {
        (try? JSONEncoder().encode(answer)) ?? Data()
    }
}
