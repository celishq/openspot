import Foundation

@MainActor
public protocol SpotsHost: PanelPresence, PanelSystem, LookSetup, PanelRoom, AppWindows, AppLife, InputState, MacService, PictureWarmup, PanelTransaction {}
