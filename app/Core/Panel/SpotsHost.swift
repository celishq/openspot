import Foundation

@MainActor
public protocol SpotsHost: PanelPresence, PanelSetup, PanelRoom, AppWindows, InputState, MacService, PictureWarmup, PanelTransaction {}
