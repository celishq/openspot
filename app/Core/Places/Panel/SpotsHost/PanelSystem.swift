import Foundation

@MainActor
public protocol PanelSystem: AnyObject {
    func applyConfig(_ config: Config)
    func setEntryKey(on isOn: Bool)
    func hold(_ keys: [GlobalKey])
    func paint(_ colours: Theme.Colours, corners: Theme.Radius)
}
