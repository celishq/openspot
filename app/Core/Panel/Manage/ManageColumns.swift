import Foundation

public enum ManageColumns {
    public static let widths = [SpotTokens.manageLocationColumn, SpotTokens.manageShortColumn, SpotTokens.manageShortColumn, SpotTokens.manageShortColumn]

    public static func count(in width: CGFloat) -> Int {
        var used = 4 * SpotTokens.manageRowPadding + SpotTokens.manageListIcon + SpotTokens.settingsGroupGap + SpotTokens.manageNameMin
        var count = 0
        for column in widths {
            used += SpotTokens.settingsGroupGap + column
            guard used <= width else { break }
            count += 1
        }
        return count
    }
}
