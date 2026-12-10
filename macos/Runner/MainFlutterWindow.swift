import AVFoundation
import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerMediaThumbChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  private func registerMediaThumbChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "lighttable/macos_thumb", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "thumbnail",
            let args = call.arguments as? [String: Any],
            let path = args["path"] as? String,
            !path.isEmpty else {
        result(nil)
        return
      }
      let maxEdge = (args["maxEdge"] as? NSNumber)?.doubleValue ?? 480.0
      DispatchQueue.global(qos: .userInitiated).async {
        let data = Self.extractThumbnail(path: path, maxEdge: maxEdge)
        DispatchQueue.main.async {
          if let data = data {
            result(FlutterStandardTypedData(bytes: data))
          } else {
            result(nil)
          }
        }
      }
    }
  }

  private static func extractThumbnail(path: String, maxEdge: Double) -> Data? {
    let url = URL(fileURLWithPath: path)
    let asset = AVURLAsset(url: url)
    let generator = AVAssetImageGenerator(asset: asset)
    generator.appliesPreferredTrackTransform = true
    generator.maximumSize = CGSize(width: maxEdge, height: maxEdge)
    generator.requestedTimeToleranceBefore = CMTime(seconds: 0.5, preferredTimescale: 600)
    generator.requestedTimeToleranceAfter = CMTime(seconds: 0.5, preferredTimescale: 600)

    let times = [
      CMTime(seconds: 0.1, preferredTimescale: 600),
      CMTime.zero,
    ]
    for time in times {
      if let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) {
        let rep = NSBitmapImageRep(cgImage: cgImage)
        if let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.78]) {
          return jpeg
        }
      }
    }

    if let image = NSImage(contentsOf: url),
       let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
      let rep = NSBitmapImageRep(cgImage: cgImage)
      if let jpeg = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.78]) {
        return jpeg
      }
    }

    return nil
  }
}
