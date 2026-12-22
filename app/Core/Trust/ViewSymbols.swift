import Foundation

struct ViewSymbols: Sendable {
    static let modules: Set<String> = ["Swift", "SwiftUI", "SwiftUICore", "CoreGraphics", "Observation", "Foundation", "Dispatch", "Symbols", "_Concurrency", "_StringProcessing", "Builtin", "__C"]
    static let foundationTypes: Set<String> = [
        "Data", "Date", "DateComponents", "DateInterval", "Calendar", "TimeZone", "Locale", "URL", "UUID", "Decimal", "Measurement",
        "IndexPath", "IndexSet", "CharacterSet", "AttributedString", "JSONDecoder", "JSONEncoder", "DateFormatter", "NumberFormatter",
        "ISO8601DateFormatter", "RelativeDateTimeFormatter", "DateComponentsFormatter", "ByteCountFormatter", "ListFormatter",
        "MeasurementFormatter", "PersonNameComponents", "ComparisonResult", "TimeInterval", "Duration", "FormatStyle", "NSRange",
    ]
    static let refusedWords = [
        "contentsOf", "write(to", "write(toFile", "Resource", "FileManager", "URLSession", "Process", "FileHandle", "UserDefaults",
        "NotificationCenter", "SwiftUI.Link", "SwiftUI.ShareLink", "SwiftUI.PasteButton", "OpenURLAction", "OpenWindowAction",
        "AsyncImage", "fileImporter", "fileExporter", "Pasteboard", "DispatchIO", "DispatchSource",
    ]
    static let functions: Set<String> = [
        "_malloc", "_calloc", "_realloc", "_free", "_malloc_size", "_memcpy", "_memmove", "_memset", "_memcmp", "_bzero", "_strlen", "___stack_chk_fail", "___stack_chk_guard",
        "___chkstk_darwin", "___isPlatformVersionAtLeast", "_objc_retain", "_objc_release", "_objc_autorelease", "_objc_allocWithZone",
        "_objc_retainAutoreleasedReturnValue", "_objc_autoreleaseReturnValue", "_objc_claimAutoreleasedReturnValue", "_objc_opt_self",
        "_CACurrentMediaTime", "_OBJC_CLASS_$_NSImage", "_OBJC_CLASS_$_NSColor", "_OBJC_CLASS_$_NSThread", "__Block_copy", "__Block_release", "__NSConcreteStackBlock", "__NSConcreteGlobalBlock", "_dispatch_async", "__dispatch_main_q", "_objc_msgSend$isMainThread", "_objc_msgSend$init", "_objc_msgSend$initWithData:",
        "_objc_msgSend$initWithSize:", "_sin", "_cos", "_tan", "_asin", "_acos", "_atan", "_atan2", "_sqrt", "_pow", "_exp", "_exp2",
        "_log", "_log2", "_log10", "_floor", "_ceil", "_round", "_trunc", "_fmod", "_hypot", "_fabs", "_sinf", "_cosf", "_atan2f",
        "_sqrtf", "_powf", "_expf", "_logf", "_floorf", "_ceilf", "_roundf", "_fmodf", "_hypotf", "___sincos_stret", "___sincosf_stret",
        "_arc4random", "_arc4random_uniform",
    ]
    static let runtime = ["_swift_", "__swift_", "__swiftEmpty", "__swiftImmortal"]
    static let refusedSource = ["unsafe", "_silgen_name", "@_cdecl", "@convention", "OpaquePointer", "_typeByName", "NSClassFromString", "Selector(", "#selector", "dlopen", "dlsym", "@_extern", "perform("]
    static let imports: Set<String> = ["SwiftUI", "Foundation", "Observation", "CoreGraphics"]
    private static let path = try! NSRegularExpression(pattern: "(?<![A-Za-z0-9_.])[A-Za-z_][A-Za-z0-9_]*(?:\\.[A-Za-z_][A-Za-z0-9_]*)+")

    let module: String

    static func refused(source: String) -> String? {
        let lowered = source.lowercased()
        if let word = refusedSource.first(where: { lowered.contains($0.lowercased()) }) { return word }
        let named = source.split(separator: "\n").compactMap { line -> String? in
            let words = line.split(whereSeparator: \.isWhitespace)
            guard let at = words.firstIndex(of: "import"), at + 1 < words.count, words[..<at].allSatisfy({ $0.hasPrefix("@") }) else { return nil }
            return String(words[at + 1])
        }
        return named.first { !imports.contains($0) }.map { "import \($0)" }
    }

    func refused(names: [String], demangled: [String]) -> String? {
        zip(names, demangled).first { !allows($0, demangled: $1) }.map { $0.hasPrefix("_$s") ? $1 : String($0.dropFirst()) }
    }

    func allows(_ name: String, demangled text: String) -> Bool {
        guard name.hasPrefix("_$s") else {
            return Self.functions.contains(name) || name.hasPrefix("_CG") || Self.runtime.contains(where: name.hasPrefix)
        }
        if Self.refusedWords.contains(where: text.contains) { return false }
        let range = NSRange(text.startIndex..., in: text)
        return Self.path.matches(in: text, range: range).allSatisfy { match in
            let path = (text as NSString).substring(with: match.range).split(separator: ".").map(String.init)
            let first = path[0]
            if first == module || Self.isGeneric(first) { return true }
            guard Self.modules.contains(first) else { return false }
            return first != "Foundation" || Self.foundationTypes.contains(path[1])
        }
    }

    private static func isGeneric(_ word: String) -> Bool {
        guard let first = word.first, first.isUppercase else { return false }
        return word.dropFirst().allSatisfy(\.isNumber) || ["Any", "Self"].contains(word)
    }
}
