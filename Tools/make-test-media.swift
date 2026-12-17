// Creates photos and videos with fixed capture dates, for testing Years Ago in the simulator.
// Uses only frameworks that ship with macOS; nothing to install.
//
// Usage:
//   swift Tools/make-test-media.swift <output-folder>
//   xcrun simctl addmedia <simulator> <output-folder>/*
//
// Capture dates are written in the Mac's current time zone, like a camera would.
// The set is built around 17 December and covers the rules of the app:
// several years with hits, single photo, single video, the current year and 1979 (both
// must not appear), the neighbouring days (must not count), February 28/29, and a
// far-apart pair of years (1 June) that makes the list scroll.

import AVFoundation
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct Item {
    enum Kind { case photo, video }
    let kind: Kind
    let date: DateComponents
}

func item(_ kind: Item.Kind, _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Item {
    Item(kind: kind, date: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
}

var items: [Item] = []
// 17 December
items += [item(.photo, 2025, 12, 17, 8, 15), item(.photo, 2025, 12, 17, 12, 40), item(.video, 2025, 12, 17, 14, 0), item(.photo, 2025, 12, 17, 19, 5)]
items += (0..<12).map { item(.photo, 2023, 12, 17, 9 + $0 / 2, ($0 % 2) * 30) }
items += [item(.video, 2023, 12, 17, 10, 10), item(.video, 2023, 12, 17, 16, 45)]
items += [item(.photo, 2021, 12, 17, 18, 30)]
items += [item(.video, 2017, 12, 17, 11, 0)]
items += (0..<5).map { item(.photo, 2010, 12, 17, 10 + $0, 0) }
items += [item(.photo, 1979, 12, 17, 12, 0)]            // before 1980: never shown
items += [item(.photo, 2026, 12, 17, 7, 0)]             // current year: never shown
items += [item(.photo, 2025, 12, 16, 23, 30), item(.photo, 2025, 12, 18, 0, 30)] // neighbouring days
// February 28/29
items += [item(.photo, 2024, 2, 29, 10, 0), item(.photo, 2024, 2, 29, 15, 0), item(.photo, 2024, 2, 28, 9, 0), item(.photo, 2023, 2, 28, 9, 0)]
// 1 June: two years far apart, so the list must scroll
items += [item(.photo, 2025, 6, 1, 12, 0), item(.photo, 1984, 6, 1, 12, 0)]

let palette: [(CGFloat, CGFloat, CGFloat)] = [
    (0.51, 0.75, 1.0), (0.98, 0.95, 0.18), (1.0, 0.72, 0.13), (1.0, 0.62, 0.80), (0.94, 0.42, 0.42), (0.18, 0.65, 0.45),
]

let calendar = Calendar(identifier: .gregorian)

func label(for item: Item, index: Int) -> String {
    let d = item.date
    return String(format: "%04d-%02d-%02d  %02d:%02d\n%@ #%d", d.year!, d.month!, d.day!, d.hour!, d.minute!, item.kind == .photo ? "photo" : "video", index)
}

func drawFrame(_ text: String, color: (CGFloat, CGFloat, CGFloat), width: Int, height: Int, shift: CGFloat = 0) -> CGImage {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
    context.setFillColor(red: color.0, green: color.1, blue: color.2, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    context.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.35)
    context.fillEllipse(in: CGRect(x: CGFloat(width) * 0.1 + shift, y: CGFloat(height) * 0.55, width: CGFloat(width) * 0.25, height: CGFloat(width) * 0.25))

    let font = CTFontCreateWithName("Helvetica-Bold" as CFString, CGFloat(width) / 14, nil)
    let attributes: [NSAttributedString.Key: Any] = [NSAttributedString.Key(kCTFontAttributeName as String): font, NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 0.1, alpha: 1)]
    var y = CGFloat(height) * 0.35
    for line in text.split(separator: "\n") {
        let ctLine = CTLineCreateWithAttributedString(NSAttributedString(string: String(line), attributes: attributes))
        context.textPosition = CGPoint(x: CGFloat(width) * 0.08, y: y)
        CTLineDraw(ctLine, context)
        y -= CGFloat(width) / 10
    }
    return context.makeImage()!
}

func writePhoto(_ item: Item, index: Int, to url: URL) {
    let d = item.date
    let image = drawFrame(label(for: item, index: index), color: palette[index % palette.count], width: 1200, height: 1600)
    let exifDate = String(format: "%04d:%02d:%02d %02d:%02d:00", d.year!, d.month!, d.day!, d.hour!, d.minute!)
    let properties: [CFString: Any] = [
        kCGImagePropertyExifDictionary: [
            kCGImagePropertyExifDateTimeOriginal: exifDate,
            kCGImagePropertyExifDateTimeDigitized: exifDate,
        ],
        kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFDateTime: exifDate],
    ]
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, properties as CFDictionary)
    precondition(CGImageDestinationFinalize(destination), "Couldn't write \(url.path)")
}

func pixelBuffer(from image: CGImage) -> CVPixelBuffer {
    var buffer: CVPixelBuffer?
    CVPixelBufferCreate(kCFAllocatorDefault, image.width, image.height, kCVPixelFormatType_32ARGB,
                        [kCVPixelBufferCGImageCompatibilityKey: true, kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary, &buffer)
    let pixelBuffer = buffer!
    CVPixelBufferLockBaseAddress(pixelBuffer, [])
    let context = CGContext(data: CVPixelBufferGetBaseAddress(pixelBuffer), width: image.width, height: image.height, bitsPerComponent: 8,
                            bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    CVPixelBufferUnlockBaseAddress(pixelBuffer, [])
    return pixelBuffer
}

func writeVideo(_ item: Item, index: Int, to url: URL) {
    let width = 960, height = 540, frames = 30
    let writer = try! AVAssetWriter(outputURL: url, fileType: .mov)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
    ])
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
    writer.add(input)

    let date = calendar.date(from: item.date)!
    let formatter = ISO8601DateFormatter()
    formatter.timeZone = .current
    let creationDate = AVMutableMetadataItem()
    creationDate.identifier = .quickTimeMetadataCreationDate
    creationDate.value = formatter.string(from: date) as NSString
    creationDate.dataType = kCMMetadataBaseDataType_UTF8 as String
    writer.metadata = [creationDate]

    writer.startWriting()
    writer.startSession(atSourceTime: .zero)
    for frame in 0..<frames {
        while !input.isReadyForMoreMediaData { usleep(1000) }
        let image = drawFrame(label(for: item, index: index), color: palette[index % palette.count], width: width, height: height, shift: CGFloat(frame) * 12)
        adaptor.append(pixelBuffer(from: image), withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 15))
    }
    input.markAsFinished()
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    precondition(writer.status == .completed, "Couldn't write \(url.path): \(String(describing: writer.error))")
}

guard CommandLine.arguments.count == 2 else {
    print("Usage: swift make-test-media.swift <output-folder>")
    exit(1)
}
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try? FileManager.default.removeItem(at: output)
try! FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

for (index, item) in items.enumerated() {
    let d = item.date
    let name = String(format: "%04d%02d%02d-%02d%02d-%02d", d.year!, d.month!, d.day!, d.hour!, d.minute!, index)
    switch item.kind {
    case .photo: writePhoto(item, index: index, to: output.appending(path: name + ".jpg"))
    case .video: writeVideo(item, index: index, to: output.appending(path: name + ".mov"))
    }
}
print("Wrote \(items.count) files to \(output.path)")
