@MainActor
public protocol ToastVoice: AnyObject {
    func play(_ chime: Chime, of toast: ToastID)
    func stop(_ toast: ToastID)
}
