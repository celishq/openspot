import Foundation

extension Call {
    /// The first value of an input in its message, such as `openspot.panel.open` of `input.openspot.event=openspot.panel.open`.
    func input(_ name: String) -> String? {
        inputs(name).first
    }

    /// Each value of an input in its message, in their order.
    func inputs(_ name: String) -> [String] {
        input.filter { $0.hasPrefix("input.\(name)=") }.map { Link.plain(String($0.dropFirst(name.count + 7))) }
    }
}
