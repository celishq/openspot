import SwiftUI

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
        case .folder: "A folder of .spot folders"
        case .github: "A public repository, or a folder in it"
        }
    }

    var mark: Image {
        switch self {
        case .folder: Image(systemName: "folder")
        case .github: Image("GitHubMark")
        }
    }
}
