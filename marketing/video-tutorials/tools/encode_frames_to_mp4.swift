import AppKit
import AVFoundation
import Foundation

let args = CommandLine.arguments
guard args.count == 6 else {
    fputs("Usage: swift encode_frames_to_mp4.swift <frames_dir> <output_mp4> <width> <height> <fps>\n", stderr)
    exit(2)
}

let framesDir = URL(fileURLWithPath: args[1], isDirectory: true)
let outputURL = URL(fileURLWithPath: args[2])
let width = Int(args[3])!
let height = Int(args[4])!
let fps = Int32(args[5])!

let fileManager = FileManager.default
if fileManager.fileExists(atPath: outputURL.path) {
    try fileManager.removeItem(at: outputURL)
}

let frameURLs = try fileManager.contentsOfDirectory(
    at: framesDir,
    includingPropertiesForKeys: nil,
    options: [.skipsHiddenFiles]
)
.filter { $0.pathExtension.lowercased() == "jpg" || $0.pathExtension.lowercased() == "png" }
.sorted { $0.lastPathComponent < $1.lastPathComponent }

guard !frameURLs.isEmpty else {
    fputs("No frames found in \(framesDir.path)\n", stderr)
    exit(1)
}

let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
let outputSettings: [String: Any] = [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: width,
    AVVideoHeightKey: height,
    AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: 6_000_000,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
    ]
]

let input = AVAssetWriterInput(mediaType: .video, outputSettings: outputSettings)
input.expectsMediaDataInRealTime = false

let sourceAttributes: [String: Any] = [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
    kCVPixelBufferWidthKey as String: width,
    kCVPixelBufferHeightKey as String: height
]

let adaptor = AVAssetWriterInputPixelBufferAdaptor(
    assetWriterInput: input,
    sourcePixelBufferAttributes: sourceAttributes
)

guard writer.canAdd(input) else {
    fputs("Cannot add video input\n", stderr)
    exit(1)
}
writer.add(input)

guard writer.startWriting() else {
    fputs("Failed to start writing: \(writer.error?.localizedDescription ?? "unknown error")\n", stderr)
    exit(1)
}
writer.startSession(atSourceTime: .zero)

func pixelBuffer(from url: URL) -> CVPixelBuffer? {
    guard let pool = adaptor.pixelBufferPool else { return nil }
    var optionalBuffer: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &optionalBuffer)
    guard let buffer = optionalBuffer else { return nil }

    CVPixelBufferLockBaseAddress(buffer, [])
    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

    guard let context = CGContext(
        data: CVPixelBufferGetBaseAddress(buffer),
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
    ) else {
        return nil
    }

    context.setFillColor(NSColor.white.cgColor)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))

    guard
        let image = NSImage(contentsOf: url),
        let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    else {
        return nil
    }

    context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
    return buffer
}

var frameIndex: Int64 = 0
for url in frameURLs {
    while !input.isReadyForMoreMediaData {
        Thread.sleep(forTimeInterval: 0.01)
    }

    autoreleasepool {
        guard let buffer = pixelBuffer(from: url) else {
            fputs("Skipping unreadable frame: \(url.path)\n", stderr)
            return
        }
        let presentationTime = CMTime(value: frameIndex, timescale: fps)
        if !adaptor.append(buffer, withPresentationTime: presentationTime) {
            fputs("Append failed at frame \(frameIndex): \(writer.error?.localizedDescription ?? "unknown error")\n", stderr)
        }
        frameIndex += 1
    }
}

input.markAsFinished()
let semaphore = DispatchSemaphore(value: 0)
writer.finishWriting {
    semaphore.signal()
}
semaphore.wait()

if writer.status == .completed {
    print("Wrote \(outputURL.path)")
} else {
    fputs("Writer failed: \(writer.error?.localizedDescription ?? "unknown error")\n", stderr)
    exit(1)
}

