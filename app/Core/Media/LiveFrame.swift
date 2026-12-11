import CoreGraphics

public enum LiveFrame: Sendable {
    case picture(CGImage)
    case movie(MovieSample)
}
