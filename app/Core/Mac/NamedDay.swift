import Foundation

enum NamedDay: Sendable {
    case christmas
    case christmasEve
    case newYear
    case newYearsEve
    case valentine
    case halloween
    case easter

    private static let words: [NamedDay: [String]] = [
        .christmas: ["christmas", "christmas day", "xmas", "weihnachten", "noël", "navidad", "natale", "natal", "kerstmis", "kerst", "boże narodzenie", "різдво"],
        .christmasEve: ["christmas eve", "heiligabend", "veille de noël", "nochebuena", "vigilia di natale", "véspera de natal", "kerstavond", "wigilia", "святвечір"],
        .newYear: ["new year", "new years", "new year's", "new year's day", "new years day", "neujahr", "nouvel an", "jour de l'an", "año nuevo", "capodanno", "ano novo", "nieuwjaar", "nowy rok", "новый год", "новий рік"],
        .newYearsEve: ["new year's eve", "new years eve", "silvester", "saint-sylvestre", "nochevieja", "san silvestro", "véspera de ano novo", "oudejaarsavond", "sylwester"],
        .valentine: ["valentine", "valentines", "valentine's", "valentine's day", "valentines day", "valentinstag", "saint-valentin", "san valentín", "san valentino", "dia de são valentim", "valentijnsdag", "walentynki", "день святого валентина"],
        .halloween: ["halloween", "хэллоуин", "гелловін"],
        .easter: ["easter", "ostern", "pâques", "pascua", "pasqua", "páscoa", "pasen", "wielkanoc"],
    ]

    private static let byWord: [String: NamedDay] = Dictionary(
        words.flatMap { day, names in names.map { (TimeWords.plain($0), day) } },
        uniquingKeysWith: { first, _ in first }
    )

    init?(words: String) {
        let name = words.hasPrefix("next ") ? String(words.dropFirst(5)) : words
        guard let day = Self.byWord[name] else { return nil }
        self = day
    }

    func next(after today: Date, in calendar: Calendar) -> Date? {
        let year = calendar.component(.year, from: today)
        for candidate in [year, year + 1] {
            guard let day = date(in: candidate, calendar: calendar), day > today else { continue }
            return day
        }
        return nil
    }

    private func date(in year: Int, calendar: Calendar) -> Date? {
        let (month, day) = monthAndDay(in: year)
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    private func monthAndDay(in year: Int) -> (Int, Int) {
        switch self {
        case .christmas: (12, 25)
        case .christmasEve: (12, 24)
        case .newYear: (1, 1)
        case .newYearsEve: (12, 31)
        case .valentine: (2, 14)
        case .halloween: (10, 31)
        case .easter: Self.easter(in: year)
        }
    }

    private static func easter(in year: Int) -> (Int, Int) {
        let a = year % 19, b = year / 100, c = year % 100
        let d = b / 4, e = b % 4, f = (b + 8) / 25, g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4, k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let count = h + l - 7 * m + 114
        return (count / 31, count % 31 + 1)
    }
}
