import Foundation

/// The blocks that Files prints for Openspot: its buttons and a row for each file or notice.
struct Rows {
    private(set) var text = ""

    /// Adds a button of the sheet's footer.
    mutating func button(_ id: String, title: String, shortcut: String, scope: String? = nil) {
        block(["button": id, "title": title, "shortcut": shortcut, "scope": scope])
    }

    /// Adds a row that opens no file, such as the notice that Spotlight indexing is off.
    mutating func notice(_ id: String, title: String, detail: String, icon: String) {
        block(["item": id, "title": title, "detail": detail, "icon": icon])
    }

    /// Adds the row of a file, with its own icon, which Tab hands on as a file.
    mutating func file(_ path: String, detail: String) {
        block(["item": path, "title": (path as NSString).lastPathComponent, "detail": detail, "icon": path, "file": path])
    }

    private mutating func block(_ pairs: KeyValuePairs<String, String?>) {
        for case let (key, value?) in pairs {
            text += "\(key)=\(Self.escaped(value))\n"
        }
        text += "\n"
    }

    private static func escaped(_ value: String) -> String {
        var result = ""
        for scalar in value.unicodeScalars {
            switch scalar {
            case "\\": result += "\\\\"
            case "\n": result += "\\n"
            case _ where scalar.value < 0x20: continue
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result
    }
}
