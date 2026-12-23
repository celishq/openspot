/// What stands at the top of a sheet.
enum Head {
    /// The name, to read and to write.
    case name
    /// The page of its day, which prints its weekday and so takes no name of the person's.
    case page(CalendarShade)
    /// The bar of a window, which holds the name and the button that deletes the sheet.
    case titleBar

    var takesName: Bool { if case .page = self { false } else { true } }
    var holdsDelete: Bool { if case .titleBar = self { true } else { false } }
}
