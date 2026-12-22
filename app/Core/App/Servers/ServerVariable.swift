import Foundation

enum ServerVariable: String {
    case relay = "OPENSPOT_RELAY", blossom = "OPENSPOT_BLOSSOM", registries = "OPENSPOT_REGISTRIES"

    func given(in environment: [String: String]) -> String? {
        environment[rawValue].flatMap { $0.isEmpty ? nil : $0 }
    }

    static func line(of variables: [ServerVariable], in environment: [String: String]) -> String? {
        let given = variables.filter { $0.given(in: environment) != nil }.map(\.rawValue)
        return given.isEmpty ? nil : "Set by " + given.joined(separator: " and ")
    }
}
