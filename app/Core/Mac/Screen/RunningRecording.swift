@MainActor
public protocol RunningRecording: AnyObject {
    var status: ScreenRecording { get }
    func watch(_ ended: @escaping @MainActor (_ fault: String?) -> Void)
    func finish() async -> ScreenRecording
}
