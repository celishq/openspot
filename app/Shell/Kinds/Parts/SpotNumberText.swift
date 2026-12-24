import OpenspotCore
import SwiftUI

struct SpotNumberText: View {
    let part: SpotPart
    @Environment(\.spotIsOnSolid) private var isOnSolid

    var body: some View {
        Group {
            if let left = part.number?.left { SpotTimeLeft(left: left) } else { words }
        }
        .foregroundStyle(SpotTheme.ink(onSolid: isOnSolid))
        .lineLimit(1)
    }

    private var words: Text {
        part.numberPieces.reduce(Text(verbatim: "")) { text, piece in
            let run = Text(verbatim: piece.text)
            return Text("\(text)\(piece.isUnit ? run.foregroundStyle(SpotTheme.ink(onSolid: isOnSolid).opacity(SpotTheme.secondary)) : run)")
        }
    }
}
