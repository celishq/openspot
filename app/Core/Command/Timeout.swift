import Foundation

public enum Timeout {
    public static let longest: TimeInterval = 86_400

    static func seconds(_ text: String?) throws -> TimeInterval? {
        guard let text else { return nil }
        guard let seconds = Manifest.Triggers.age(text), seconds <= longest else {
            throw SpotError.fault("`--timeout` takes a time of up to 24 hours, such as `90s`, `10m` or `2h`: \(text)")
        }
        return seconds
    }
}
