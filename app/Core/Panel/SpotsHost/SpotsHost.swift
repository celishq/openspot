import Foundation

@MainActor
public protocol SpotsHost: PanelPresence, PanelSetup, LookSetup, PanelRoom, AppWindows, InputState, MacService, PictureWarmup, PanelTransaction {}
