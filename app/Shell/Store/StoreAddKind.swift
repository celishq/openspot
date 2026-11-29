enum StoreAddKind: CaseIterable {
    case folder
    case github

    var title: String {
        switch self {
        case .folder: "Folder on this Mac"
        case .github: "GitHub repository"
        }
    }

    var detail: String {
        switch self {
        case .folder: "A folder of .spot folders, such as one a friend shares with you"
        case .github: "A link to a public repository, or to a folder of it"
        }
    }

    var symbol: String {
        switch self {
        case .folder: "folder"
        case .github: "globe"
        }
    }
}
