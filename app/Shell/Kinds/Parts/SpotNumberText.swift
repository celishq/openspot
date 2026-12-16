import OpenspotCore
import SwiftUI

struct SpotNumberText: View {
    let part: SpotPart
    @Environment(\.spotIsOnSolid) private var isOnSolid

    var body: some View {
        part.numberPieces.reduce(Text(verbatim: "")) { text, piece in
            let run = Text(verbatim: piece.text)
            return Text("\(text)\(piece.isUnit ? run.foregroundStyle(SpotTheme.ink(onSolid: isOnSolid).opacity(SpotTheme.secondary)) : run)")
        }
        .foregroundStyle(SpotTheme.ink(onSolid: isOnSolid))
        .lineLimit(1)
    }
}
