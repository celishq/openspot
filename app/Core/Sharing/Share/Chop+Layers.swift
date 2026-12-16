extension Chop {
    public func file(of layer: ChopLayer) -> String? {
        switch layer {
        case .shape: shape
        case .body: body
        case .relief: art
        case .finish: mask
        }
    }
}
