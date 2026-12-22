import Foundation

@MainActor
public protocol SpotsHost: PanelPresence, PanelSystem, PanelRoom, AppWindows, AppLife, InputState, MacService, PictureWarmup, PanelTransaction {}
