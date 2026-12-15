import CoreGraphics

struct TilePicture<Subject: Equatable> {
    let subject: Subject
    let size: CGSize
    var isWhole = true
    let image: CGImage

    var bytes: Int {
        image.bytesPerRow * image.height
    }

    func shows(_ subject: Subject?, size: CGSize) -> Bool {
        isWhole && self.size == size && self.subject == subject
    }
}
