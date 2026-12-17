import Foundation

@MainActor
public protocol PanelSetup: AnyObject {
    func applyConfig(_ config: Config)
    func setEntryKey(on isOn: Bool)
    func hold(_ keys: [GlobalKey])
    func paint(_ colours: Theme.Colours, corners: Theme.Radius)
    func wear(_ skin: Skin?)
    func wear(spots: [String: Skin?])
}

extension PanelSetup {
    public func wear(_ skin: Skin?) {}
    public func wear(spots: [String: Skin?]) {}
}
