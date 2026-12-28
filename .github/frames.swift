import AVFoundation
import CoreImage

// Saves every frame of a screen recording that differs from the one before, named by the time it was on screen.
let video = URL(fileURLWithPath: CommandLine.arguments[1]), folder = URL(fileURLWithPath: CommandLine.arguments[2]), start = Double(CommandLine.arguments[3])!
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let asset = AVURLAsset(url: video), track = asset.tracks(withMediaType: .video)[0]
let reader = try AVAssetReader(asset: asset)
let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
reader.add(output); reader.startReading()
let context = CIContext(); var last: [Int] = []; var all = 0, saved = 0
while let sample = output.copyNextSampleBuffer() {
    guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
    all += 1
    CVPixelBufferLockBaseAddress(buffer, .readOnly)
    let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer), row = CVPixelBufferGetBytesPerRow(buffer)
    let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
    var now: [Int] = []
    for y in stride(from: 5, to: h, by: h / 90) { for x in stride(from: 5, to: w, by: w / 60) { now.append(Int(base[y * row + x * 4 + 1])) } }
    CVPixelBufferUnlockBaseAddress(buffer, .readOnly)
    let change = last.count == now.count ? Double(zip(last, now).reduce(0) { $0 + abs($1.0 - $1.1) }) / Double(now.count) : 999
    guard change > 0.4 else { continue }
    last = now; saved += 1
    let time = start + CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
    let scale = 420 / CGFloat(w), image = CIImage(cvPixelBuffer: buffer).transformed(by: .init(scaleX: scale, y: scale))
    try context.writeJPEGRepresentation(of: image, to: folder.appendingPathComponent(String(format: "%.3f.jpg", time)), colorSpace: CGColorSpaceCreateDeviceRGB())
}
print("frames", all, "saved", saved)
