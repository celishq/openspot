import Foundation

enum ImageCall: NounCall {
    case text(file: String?)
    case codes(file: String?)

    static let noun = CommandNoun("image", group: .mac, verbs: [
        CommandVerb("text", "[file | -]", "Prints the text in the picture, a PNG, JPEG, HEIC or TIFF in the file or on stdin, one line for each line it finds.") { words in
            file(in: words.fit).map { Self.text(file: $0) }
        },
        CommandVerb("codes", "[file | -]", "Prints `code=` and `kind=` of each QR code and barcode in the picture, in the file or on stdin.") { words in
            file(in: words.fit).map { Self.codes(file: $0) }
        }
    ])

    private static func file(in fit: CommandForm.Words?) -> String?? {
        guard let fit, fit.rest.count <= 1 else { return nil }
        return .some(fit.rest.first.flatMap { $0 == "-" ? nil : $0 })
    }

    func rule(_ rule: CallRule, spot: String?) -> CallRule {
        guard file == nil else { return rule }
        var rule = rule
        rule.flags.insert(.readsInput)
        return rule
    }

    private var file: String? {
        switch self {
        case .text(let file), .codes(let file): file
        }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        CommandAnswer.work { [mac = context.mac.images, folder = context.folder, stdin = context.stdin, file] in
            guard let mac else { throw SpotError.fault("This Mac cannot read pictures.") }
            let image = if let file { try Data(contentsOf: URL(fileURLWithPath: file, relativeTo: folder)) } else { await stdin.bytes() }
            guard !image.isEmpty else { return "" }
            switch self {
            case .text: return try await mac.text(in: image).map { $0 + "\n" }.joined()
            case .codes: return try await mac.codes(in: image).map(\.block.text).joined(separator: "\n")
            }
        }
    }
}
