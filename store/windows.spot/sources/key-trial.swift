import CoreGraphics
import Foundation

/// Answers `keys` with what each key makes of the area and quits, so a test reaches the board's rules with no window.
/// A key is an arrow, such as `left`, `shift+left` or `option+left`, a cell under the pointer, such as `0,0`, or a drag of cells, such as `0,0-2,5`.
enum KeyTrial {
    static func run(_ arguments: [String]) -> Never {
        func rect(_ text: String) -> CGRect? {
            let numbers = text.split(separator: " ").compactMap { Double($0) }
            return numbers.count == 4 ? CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3]) : nil
        }
        let rects = arguments.dropFirst().prefix(2).map { $0.split(separator: ";").compactMap { rect(String($0)) } }
        guard rects.count == 2, let window = rects[0].first, !rects[1].isEmpty else {
            FileHandle.standardError.write(Data("Use: windows keys '<x y width height>' '<area>[;<area>]...' <key>...\n".utf8))
            exit(2)
        }
        var desk = Desk(displays: rects[1], window: window)
        for key in arguments.dropFirst(3) {
            let parts = key.split(separator: "+").map(String.init)
            if let way = parts.last.flatMap(Desk.Way.init) {
                desk.press(parts.count == 1 ? .place : parts[0] == "shift" ? .size : .slide, way)
            } else {
                let corners = key.split(separator: "-").map { $0.split(separator: ",").compactMap { Int($0) } }
                desk.point(from: (corners[0][0], corners[0][1]), to: (corners.last![0], corners.last![1]), columns: Board.columns, rows: Board.rows)
            }
            print("\(desk.frame?.words ?? "")|\(desk.area?.words ?? "")")
        }
        exit(0)
    }
}
