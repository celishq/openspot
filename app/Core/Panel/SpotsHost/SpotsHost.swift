import Foundation

@MainActor
public protocol SpotsHost: PanelPresence, PanelSetup, PanelRoom, AppWindows, AppLife, InputState, MacService, PictureWarmup, PanelTransaction {}
