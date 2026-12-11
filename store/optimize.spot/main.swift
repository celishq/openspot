#!/usr/bin/env swift

// Openspot builds this file into `optimize`. The action reads a picture with `openspot pipe in`, makes it smaller and
// sends it on with `openspot pipe out`. A picture longer than 2048 pixels on a side shrinks to that size. An opaque
// picture becomes a JPEG; one with see-through pixels stays a PNG. When the result is no smaller, the picture goes on
// as it came.
import CoreGraphics
import Foundation
import ImageIO

let longestSide = 2048
let quality = 0.7

/// Runs `openspot` with these words, hands it the bytes on its stdin, and gives back its status and what it printed. It
/// stays in this program's process group, since Openspot knows the call by that group.
func openspot(_ words: [String], input: Data? = nil) -> (status: Int32, output: Data) {
    var given: [Int32] = [0, 0]
    var printed: [Int32] = [0, 0]
    guard pipe(&given) == 0, pipe(&printed) == 0 else { return (1, Data()) }
    var actions: posix_spawn_file_actions_t?
    posix_spawn_file_actions_init(&actions)
    if input == nil {
        posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0)
    } else {
        posix_spawn_file_actions_adddup2(&actions, given[0], 0)
    }
    posix_spawn_file_actions_adddup2(&actions, printed[1], 1)
    for end in given + printed { posix_spawn_file_actions_addclose(&actions, end) }
    let arguments = (["openspot"] + words).map { strdup($0) } + [nil]
    var process: pid_t = 0
    let spawned = posix_spawnp(&process, "openspot", &actions, nil, arguments, environ)
    posix_spawn_file_actions_destroy(&actions)
    arguments.forEach { free($0) }
    close(given[0])
    close(printed[1])
    let writing = FileHandle(fileDescriptor: given[1], closeOnDealloc: true)
    let reading = FileHandle(fileDescriptor: printed[0], closeOnDealloc: true)
    guard spawned == 0 else { return (1, Data()) }
    if let input { try? writing.write(contentsOf: input) }
    try? writing.close()
    let output = reading.readDataToEndOfFile()
    var status: Int32 = 0
    waitpid(process, &status, 0)
    return (status & 0x7f == 0 ? (status >> 8) & 0xff : 128 + status & 0x7f, output)
}

/// Whether any pixel of the picture lets what is under it show through.
func seesThrough(_ picture: CGImage) -> Bool {
    guard ![.none, .noneSkipFirst, .noneSkipLast].contains(picture.alphaInfo) else { return false }
    let width = picture.width
    let height = picture.height
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
          let pixels = context.data else { return true }
    context.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
    let bytes = pixels.bindMemory(to: UInt8.self, capacity: width * height * 4)
    return stride(from: 3, to: width * height * 4, by: 4).contains { bytes[$0] < 255 }
}

/// The picture made smaller, or nil when the bytes hold no picture.
func optimized(_ bytes: Data) -> Data? {
    guard let source = CGImageSourceCreateWithData(bytes as CFData, nil), CGImageSourceGetCount(source) > 0,
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
          let width = properties[kCGImagePropertyPixelWidth] as? Int, let height = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: min(longestSide, max(width, height))
    ]
    guard let picture = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
    let type = seesThrough(picture) ? "public.png" : "public.jpeg"
    let result = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(result, type as CFString, 1, nil) else { return nil }
    CGImageDestinationAddImage(destination, picture, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { return nil }
    return result.length < bytes.count ? result as Data : bytes
}

guard CommandLine.arguments.dropFirst().first == "optimize" else { exit(0) }
signal(SIGPIPE, SIG_IGN)
let given = openspot(["pipe", "in"])
guard given.status == 0 else { exit(given.status) }
guard !given.output.isEmpty else { exit(0) }
guard let smaller = optimized(given.output) else {
    FileHandle.standardError.write(Data("Optimize takes a picture, such as a PNG or a JPEG.\n".utf8))
    exit(1)
}
exit(openspot(["pipe", "out"], input: smaller).status)
