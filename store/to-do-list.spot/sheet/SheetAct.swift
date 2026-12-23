/// What the person did on a sheet that the desk answers.
enum SheetAct {
    /// Its words, its name or its place are new.
    case changed
    /// A tick finished its list.
    case finished
    /// It was dragged to another place.
    case moved
    /// It wears another look.
    case dressed
    /// The keys left it.
    case left
    case add, throwAway
}
