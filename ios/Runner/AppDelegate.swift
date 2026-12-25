import AVFoundation
import CoreImage
import Flutter
import ImageIO
import MobileCoreServices
import Photos
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "com.jikaichen.album_viewer/live_photo_composer",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "composeLivePhoto":
        guard let args = call.arguments as? [String: Any],
              let stillPath = args["stillPath"] as? String,
              let pairedStillPath = args["pairedStillPath"] as? String,
              let outputVideoPath = args["outputVideoPath"] as? String,
              let slots = args["slots"] as? [[String: Any]] else {
          result(FlutterError(code: "INVALID_ARGS", message: "Missing arguments", details: nil))
          return
        }
        let basePngPath = (args["basePngPath"] as? String) ?? stillPath
        DispatchQueue.global(qos: .userInitiated).async {
          do {
            let output = try LivePhotoComposer.compose(
              stillPath: stillPath,
              basePngPath: basePngPath,
              pairedStillPath: pairedStillPath,
              outputVideoPath: outputVideoPath,
              slots: slots
            )
            DispatchQueue.main.async { result(output) }
          } catch {
            DispatchQueue.main.async {
              result(FlutterError(code: "COMPOSE_FAILED", message: error.localizedDescription, details: nil))
            }
          }
        }
      case "shareLivePhoto":
        guard let args = call.arguments as? [String: Any],
              let stillPath = args["stillPath"] as? String,
              let videoPath = args["videoPath"] as? String else {
          result(false)
          return
        }
        var originRect: CGRect?
        if let x = args["originX"] as? Double,
           let y = args["originY"] as? Double,
           let w = args["originW"] as? Double,
           let h = args["originH"] as? Double {
          originRect = CGRect(x: x, y: y, width: w, height: h)
        }
        LivePhotoComposer.shareLivePhoto(
          stillPath: stillPath,
          videoPath: videoPath,
          originRect: originRect,
          completion: { ok in result(ok) }
        )
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

/// Native iOS Live Photo composer for share cards.
///
/// Mirrors the exact layered composition and slot geometry defined in Dart:
/// - `lib/share/share_card.dart`
/// - `lib/share/share_layout_slots.dart` (`SharePhotoSlot`, including `quad` for `frames`)
/// - `lib/share/share_live_layers.dart` (`composeShareCardLayers`: `basePng` + per-slot `overlayPng`)
/// - `lib/share/share_live_photo_composer.dart` (`ShareLivePhotoComposer`)
/// - Share templates:
///   `lib/share/share_desk.dart`, `lib/share/share_board.dart`,
///   `lib/share/share_gallery.dart`, `lib/share/share_album.dart`,
///   `lib/share/share_frames.dart`, `lib/share/share_film.dart`,
///   `lib/share/share_polaroid.dart`, `lib/share/share_newspaper.dart`,
///   `lib/share/share_collage.dart`, `lib/share/share_print.dart`
private enum LivePhotoComposer {
  struct Slot {
    let centerX: CGFloat
    let centerY: CGFloat
    let width: CGFloat
    let height: CGFloat
    let rotation: CGFloat
    let zOrder: Int
    let videoPath: String
    let overlayPngPath: String?
    let includeAudio: Bool
    let grayscale: Bool
    /// Optional 4-point normalized quad `[tl, tr, br, bl]` for `lib/share/share_frames.dart`.
    let quad: [CGPoint]?
  }

  final class VideoSource {
    let slot: Slot
    let reader: AVAssetReader
    let output: AVAssetReaderTrackOutput
    let preferredTransform: CGAffineTransform
    let overlayImage: CIImage?
    var currentImage: CIImage?
    var nextSample: CMSampleBuffer?
    var finished = false

    init?(slot: Slot, outW: Int, outH: Int) {
      let url = URL(fileURLWithPath: slot.videoPath)
      let asset = AVURLAsset(url: url)
      guard let track = asset.tracks(withMediaType: .video).first,
            let reader = try? AVAssetReader(asset: asset) else {
        return nil
      }
      let settings: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
      ]
      let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
      output.alwaysCopiesSampleData = false
      guard reader.canAdd(output) else { return nil }
      reader.add(output)
      guard reader.startReading() else { return nil }

      var scaledOverlay: CIImage?
      if let ovPath = slot.overlayPngPath,
         let ovCI = CIImage(contentsOf: URL(fileURLWithPath: ovPath)),
         ovCI.extent.width > 0, ovCI.extent.height > 0 {
        scaledOverlay = ovCI
          .transformed(by: CGAffineTransform(
            scaleX: CGFloat(outW) / ovCI.extent.width,
            y: CGFloat(outH) / ovCI.extent.height
          ))
          .cropped(to: CGRect(x: 0, y: 0, width: outW, height: outH))
      }

      self.slot = slot
      self.reader = reader
      self.output = output
      self.preferredTransform = track.preferredTransform
      self.overlayImage = scaledOverlay
      self.nextSample = output.copyNextSampleBuffer()
      if let first = self.nextSample, let buf = CMSampleBufferGetImageBuffer(first) {
        self.currentImage = Self.orientedImage(from: buf, transform: track.preferredTransform)
      }
    }

    func image(at time: CMTime) -> CIImage? {
      while !finished, let sample = nextSample {
        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
        if CMTimeCompare(pts, time) <= 0 {
          if let buf = CMSampleBufferGetImageBuffer(sample) {
            currentImage = Self.orientedImage(from: buf, transform: preferredTransform)
          }
          nextSample = output.copyNextSampleBuffer()
          if nextSample == nil { finished = true }
        } else {
          break
        }
      }
      return currentImage
    }

    private static func orientedImage(from buffer: CVPixelBuffer, transform: CGAffineTransform) -> CIImage {
      var ci = CIImage(cvPixelBuffer: buffer)
      let angle = atan2(transform.b, transform.a)
      if abs(angle) > 0.01 {
        ci = ci.transformed(by: CGAffineTransform(rotationAngle: -angle))
        ci = ci.transformed(by: CGAffineTransform(translationX: -ci.extent.origin.x, y: -ci.extent.origin.y))
      }
      return ci
    }
  }

  static func compose(
    stillPath: String,
    basePngPath: String,
    pairedStillPath: String,
    outputVideoPath: String,
    slots rawSlots: [[String: Any]]
  ) throws -> [String: String] {
    let parsedSlots: [Slot] = rawSlots.compactMap { map in
      guard let videoPath = map["videoPath"] as? String else { return nil }
      var quadPts: [CGPoint]?
      if let rawQuad = map["quad"] as? [[String: Any]], rawQuad.count == 4 {
        quadPts = rawQuad.map { pt in
          CGPoint(
            x: CGFloat((pt["x"] as? NSNumber)?.doubleValue ?? 0),
            y: CGFloat((pt["y"] as? NSNumber)?.doubleValue ?? 0)
          )
        }
      }
      return Slot(
        centerX: CGFloat((map["centerX"] as? NSNumber)?.doubleValue ?? 0.5),
        centerY: CGFloat((map["centerY"] as? NSNumber)?.doubleValue ?? 0.5),
        width: CGFloat((map["width"] as? NSNumber)?.doubleValue ?? 0.3),
        height: CGFloat((map["height"] as? NSNumber)?.doubleValue ?? 0.3),
        rotation: CGFloat((map["rotation"] as? NSNumber)?.doubleValue ?? 0),
        zOrder: (map["zOrder"] as? NSNumber)?.intValue ?? 0,
        videoPath: videoPath,
        overlayPngPath: map["overlayPngPath"] as? String,
        includeAudio: (map["includeAudio"] as? NSNumber)?.boolValue ?? true,
        grayscale: (map["grayscale"] as? NSNumber)?.boolValue ?? false,
        quad: quadPts
      )
    }.sorted { $0.zOrder < $1.zOrder }

    let stillURL = URL(fileURLWithPath: stillPath)
    let baseURL = URL(fileURLWithPath: basePngPath)
    guard let baseCI = CIImage(contentsOf: baseURL) ?? CIImage(contentsOf: stillURL) else {
      throw NSError(domain: "LivePhotoComposer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Cannot load base image"])
    }

    let maxSide: CGFloat = 1440
    let srcW = baseCI.extent.width
    let srcH = baseCI.extent.height
    let scale = min(1.0, maxSide / max(srcW, srcH))
    let outW = max(2, Int((srcW * scale).rounded()) & ~1)
    let outH = max(2, Int((srcH * scale).rounded()) & ~1)

    let scaledBase = baseCI
      .transformed(by: CGAffineTransform(scaleX: CGFloat(outW) / srcW, y: CGFloat(outH) / srcH))
      .cropped(to: CGRect(x: 0, y: 0, width: outW, height: outH))

    let sources = parsedSlots.compactMap { VideoSource(slot: $0, outW: outW, outH: outH) }
    var maxSeconds = 1.5
    for slot in parsedSlots {
      let asset = AVURLAsset(url: URL(fileURLWithPath: slot.videoPath))
      let dur = CMTimeGetSeconds(asset.duration)
      if dur.isFinite && dur > 0 {
        maxSeconds = max(maxSeconds, dur)
      }
    }
    maxSeconds = min(maxSeconds, 6.0)

    let assetIdentifier = UUID().uuidString
    try writePairedStill(sourceURL: stillURL, destURL: URL(fileURLWithPath: pairedStillPath), assetIdentifier: assetIdentifier)

    let outURL = URL(fileURLWithPath: outputVideoPath)
    try? FileManager.default.removeItem(at: outURL)

    let writer = try AVAssetWriter(outputURL: outURL, fileType: .mov)
    let idMeta = AVMutableMetadataItem()
    idMeta.key = "com.apple.quicktime.content.identifier" as NSString
    idMeta.keySpace = .quickTimeMetadata
    idMeta.value = assetIdentifier as NSString
    idMeta.dataType = "com.apple.metadata.datatype.UTF-8"
    writer.metadata = [idMeta]

    let videoSettings: [String: Any] = [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: outW,
      AVVideoHeightKey: outH,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: 6_000_000,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
      ],
    ]
    let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    videoInput.expectsMediaDataInRealTime = false

    let adaptorAttrs: [String: Any] = [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: outW,
      kCVPixelBufferHeightKey as String: outH,
    ]
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: videoInput,
      sourcePixelBufferAttributes: adaptorAttrs
    )
    writer.add(videoInput)

    let metaSpec: [String: Any] = [
      kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as String: "mdta/com.apple.quicktime.still-image-time",
      kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as String: "com.apple.metadata.datatype.int8",
    ]
    var metaFormatDesc: CMFormatDescription?
    CMMetadataFormatDescriptionCreateWithMetadataSpecifications(
      allocator: kCFAllocatorDefault,
      metadataType: kCMMetadataFormatType_Boxed,
      metadataSpecifications: [metaSpec] as CFArray,
      formatDescriptionOut: &metaFormatDesc
    )
    var metaAdaptor: AVAssetWriterInputMetadataAdaptor?
    if let desc = metaFormatDesc {
      let metaInput = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: desc)
      metaAdaptor = AVAssetWriterInputMetadataAdaptor(assetWriterInput: metaInput)
      writer.add(metaInput)
    }

    // Optional mixed audio track from all slots with `includeAudio == true`.
    let audioMix = prepareAudioReader(slots: parsedSlots, maxSeconds: maxSeconds)
    var audioInput: AVAssetWriterInput?
    if audioMix != nil {
      let audioSettings: [String: Any] = [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVNumberOfChannelsKey: 2,
        AVSampleRateKey: 44100,
        AVEncoderBitRateKey: 128_000,
      ]
      let input = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
      input.expectsMediaDataInRealTime = false
      if writer.canAdd(input) {
        writer.add(input)
        audioInput = input
      }
    }

    guard writer.startWriting() else {
      throw writer.error ?? NSError(domain: "LivePhotoComposer", code: 2, userInfo: nil)
    }
    writer.startSession(atSourceTime: .zero)

    let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    let fps: Int32 = 30
    let totalFrames = max(1, Int((maxSeconds * Double(fps)).rounded()))
    let outRect = CGRect(x: 0, y: 0, width: outW, height: outH)

    // Feed metadata, video, and audio concurrently via `requestMediaDataWhenReady`
    // so AVAssetWriter can interleave tracks without ever deadlocking.
    let group = DispatchGroup()

    if let metaAdaptor = metaAdaptor {
      let metaInput = metaAdaptor.assetWriterInput
      let metaQueue = DispatchQueue(label: "com.jikaichen.album_viewer.live.meta")
      var metaDone = false
      group.enter()
      metaInput.requestMediaDataWhenReady(on: metaQueue) {
        if metaDone { return }
        if writer.status == .writing, metaInput.isReadyForMoreMediaData {
          let stillItem = AVMutableMetadataItem()
          stillItem.key = "com.apple.quicktime.still-image-time" as NSString
          stillItem.keySpace = .quickTimeMetadata
          stillItem.value = NSNumber(value: 0)
          stillItem.dataType = "com.apple.metadata.datatype.int8"
          let timedGroup = AVTimedMetadataGroup(
            items: [stillItem],
            timeRange: CMTimeRange(start: .zero, duration: CMTime(value: 1, timescale: 30))
          )
          metaAdaptor.append(timedGroup)
        }
        metaDone = true
        metaInput.markAsFinished()
        group.leave()
      }
    }

    let videoQueue = DispatchQueue(label: "com.jikaichen.album_viewer.live.video")
    var frameIdx = 0
    var videoDone = false
    group.enter()
    videoInput.requestMediaDataWhenReady(on: videoQueue) {
      while !videoDone && videoInput.isReadyForMoreMediaData {
        if writer.status != .writing || frameIdx >= totalFrames {
          videoDone = true
          videoInput.markAsFinished()
          group.leave()
          return
        }
        autoreleasepool {
          let pts = CMTime(value: CMTimeValue(frameIdx), timescale: fps)
          var composed = scaledBase
          // Render in exact Dart zOrder: video_k -> overlay_k (borders, shadows, pins, stickers, upper cards).
          for source in sources {
            if let frameImg = source.image(at: pts),
               let placed = placeVideoFrame(
                 frameImg,
                 slot: source.slot,
                 outW: CGFloat(outW),
                 outH: CGFloat(outH),
                 outRect: outRect
               ) {
              composed = placed.composited(over: composed)
            }
            if let overlay = source.overlayImage {
              composed = overlay.composited(over: composed)
            }
          }
          if let pool = adaptor.pixelBufferPool {
            var pixelBuffer: CVPixelBuffer?
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer)
            if status == kCVReturnSuccess, let buf = pixelBuffer {
              ciContext.render(composed, to: buf, bounds: outRect, colorSpace: CGColorSpaceCreateDeviceRGB())
              _ = adaptor.append(buf, withPresentationTime: pts)
            }
          }
        }
        frameIdx += 1
      }
    }

    if let (audioReader, audioOutput) = audioMix, let aInput = audioInput {
      let audioQueue = DispatchQueue(label: "com.jikaichen.album_viewer.live.audio")
      let readerStarted = audioReader.startReading()
      var audioDone = false
      group.enter()
      aInput.requestMediaDataWhenReady(on: audioQueue) {
        if audioDone { return }
        if !readerStarted {
          audioDone = true
          aInput.markAsFinished()
          group.leave()
          return
        }
        while !audioDone && aInput.isReadyForMoreMediaData {
          if writer.status != .writing {
            audioDone = true
            audioReader.cancelReading()
            aInput.markAsFinished()
            group.leave()
            return
          }
          if let sample = audioOutput.copyNextSampleBuffer() {
            if !aInput.append(sample) {
              audioDone = true
              audioReader.cancelReading()
              aInput.markAsFinished()
              group.leave()
              return
            }
          } else {
            audioDone = true
            aInput.markAsFinished()
            group.leave()
            return
          }
        }
      }
    }

    group.wait()

    let sema = DispatchSemaphore(value: 0)
    writer.finishWriting { sema.signal() }
    sema.wait()

    if writer.status != .completed {
      throw writer.error ?? NSError(domain: "LivePhotoComposer", code: 3, userInfo: nil)
    }
    return ["stillPath": pairedStillPath, "videoPath": outputVideoPath]
  }

  /// Mixes audio tracks from all Live Photo slots where `includeAudio == true`
  /// into a single linear-PCM reader stream for `AVAssetWriter`.
  private static func prepareAudioReader(
    slots: [Slot],
    maxSeconds: Double
  ) -> (AVAssetReader, AVAssetReaderAudioMixOutput)? {
    let composition = AVMutableComposition()
    var addedTracks: [AVAssetTrack] = []
    let maxTime = CMTime(seconds: maxSeconds, preferredTimescale: 600)
    for slot in slots where slot.includeAudio {
      let asset = AVURLAsset(url: URL(fileURLWithPath: slot.videoPath))
      guard let srcTrack = asset.tracks(withMediaType: .audio).first,
            let dstTrack = composition.addMutableTrack(
              withMediaType: .audio,
              preferredTrackID: kCMPersistentTrackID_Invalid
            ) else { continue }
      let trackDur = srcTrack.timeRange.duration
      let effectiveDur = (trackDur.isValid && trackDur.seconds > 0) ? trackDur : asset.duration
      let dur = CMTimeMinimum(effectiveDur, maxTime)
      if CMTimeCompare(dur, .zero) <= 0 { continue }
      do {
        try dstTrack.insertTimeRange(CMTimeRange(start: .zero, duration: dur), of: srcTrack, at: .zero)
        addedTracks.append(dstTrack)
      } catch {
        continue
      }
    }
    guard !addedTracks.isEmpty,
          let reader = try? AVAssetReader(asset: composition) else { return nil }
    let pcmSettings: [String: Any] = [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: 44100,
      AVNumberOfChannelsKey: 2,
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ]
    let output = AVAssetReaderAudioMixOutput(audioTracks: addedTracks, audioSettings: pcmSettings)
    guard reader.canAdd(output) else { return nil }
    reader.add(output)
    return (reader, output)
  }

  /// Places a single video frame into its slot window, supporting both:
  /// - 4-point irregular quadrilateral perspective warp (`lib/share/share_frames.dart`)
  /// - Rotated rectangular window (`share_desk.dart`, `share_board.dart`, `share_gallery.dart`,
  ///   `share_album.dart`, `share_film.dart`, `share_polaroid.dart`).
  private static func placeVideoFrame(
    _ rawFrameImg: CIImage,
    slot s: Slot,
    outW: CGFloat,
    outH: CGFloat,
    outRect: CGRect
  ) -> CIImage? {
    let frameImg: CIImage = s.grayscale
      ? rawFrameImg.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0.0])
      : rawFrameImg
    let fw = frameImg.extent.width
    let fh = frameImg.extent.height
    guard fw > 0, fh > 0 else { return nil }

    if let quad = s.quad, quad.count == 4 {
      // Convert normalized top-left coordinates to CoreImage bottom-left coordinates.
      let tl = CGPoint(x: quad[0].x * outW, y: (1.0 - quad[0].y) * outH)
      let tr = CGPoint(x: quad[1].x * outW, y: (1.0 - quad[1].y) * outH)
      let br = CGPoint(x: quad[2].x * outW, y: (1.0 - quad[2].y) * outH)
      let bl = CGPoint(x: quad[3].x * outW, y: (1.0 - quad[3].y) * outH)

      let destW = hypot(tr.x - tl.x, tr.y - tl.y)
      let destH = hypot(bl.x - tl.x, bl.y - tl.y)
      guard destW > 0, destH > 0 else { return nil }

      // Aspect-fill crop source frame to match the quad's proportions before perspective warp.
      let cover = max(destW / fw, destH / fh)
      let cropW = destW / cover
      let cropH = destH / cover
      let cropRect = CGRect(
        x: frameImg.extent.midX - cropW / 2,
        y: frameImg.extent.midY - cropH / 2,
        width: cropW,
        height: cropH
      )
      let cropped = frameImg
        .cropped(to: cropRect)
        .transformed(by: CGAffineTransform(translationX: -cropRect.origin.x, y: -cropRect.origin.y))

      if let filter = CIFilter(name: "CIPerspectiveTransform") {
        filter.setValue(cropped, forKey: kCIInputImageKey)
        filter.setValue(CIVector(cgPoint: tl), forKey: "inputTopLeft")
        filter.setValue(CIVector(cgPoint: tr), forKey: "inputTopRight")
        filter.setValue(CIVector(cgPoint: br), forKey: "inputBottomRight")
        filter.setValue(CIVector(cgPoint: bl), forKey: "inputBottomLeft")
        if let warped = filter.outputImage {
          return warped.cropped(to: outRect)
        }
      }
    }

    let winW = s.width * outW
    let winH = s.height * outH
    guard winW > 0, winH > 0 else { return nil }

    let fillScale = max(winW / fw, winH / fh)
    let scaled = frameImg
      .transformed(by: CGAffineTransform(translationX: -frameImg.extent.midX, y: -frameImg.extent.midY))
      .transformed(by: CGAffineTransform(scaleX: fillScale, y: fillScale))
      .cropped(to: CGRect(x: -winW / 2, y: -winH / 2, width: winW, height: winH))

    let cx = s.centerX * outW
    let cy = (1.0 - s.centerY) * outH
    return scaled
      .transformed(by: CGAffineTransform(rotationAngle: -s.rotation))
      .transformed(by: CGAffineTransform(translationX: cx, y: cy))
      .cropped(to: outRect)
  }

  private static func writePairedStill(sourceURL: URL, destURL: URL, assetIdentifier: String) throws {
    guard let src = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
          let cgImage = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
      throw NSError(domain: "LivePhotoComposer", code: 4, userInfo: [NSLocalizedDescriptionKey: "Cannot decode still"])
    }
    try? FileManager.default.removeItem(at: destURL)
    guard let dest = CGImageDestinationCreateWithURL(destURL as CFURL, kUTTypeJPEG, 1, nil) else {
      throw NSError(domain: "LivePhotoComposer", code: 5, userInfo: nil)
    }
    var props = (CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any]) ?? [:]
    var appleMaker = (props[kCGImagePropertyMakerAppleDictionary as String] as? [String: Any]) ?? [:]
    appleMaker["17"] = assetIdentifier
    props[kCGImagePropertyMakerAppleDictionary as String] = appleMaker
    props[kCGImageDestinationLossyCompressionQuality as String] = 0.90
    CGImageDestinationAddImage(dest, cgImage, props as CFDictionary)
    guard CGImageDestinationFinalize(dest) else {
      throw NSError(domain: "LivePhotoComposer", code: 6, userInfo: nil)
    }
  }

  static func shareLivePhoto(
    stillPath: String,
    videoPath: String,
    originRect: CGRect?,
    completion: @escaping (Bool) -> Void
  ) {
    let stillURL = URL(fileURLWithPath: stillPath)
    let videoURL = URL(fileURLWithPath: videoPath)
    let placeholder = UIImage(contentsOfFile: stillPath)
    var completed = false

    func finishOnce(_ ok: Bool) {
      DispatchQueue.main.async {
        guard !completed else { return }
        completed = true
        completion(ok)
      }
    }

    PHLivePhoto.request(
      withResourceFileURLs: [stillURL, videoURL],
      placeholderImage: placeholder,
      targetSize: .zero,
      contentMode: .aspectFit
    ) { livePhoto, info in
      let isDegraded = (info[PHLivePhotoInfoIsDegradedKey] as? Bool) ?? false
      let cancelled = (info[PHLivePhotoInfoCancelledKey] as? Bool) ?? false
      let hasError = info[PHLivePhotoInfoErrorKey] != nil
      if isDegraded && !cancelled && !hasError { return }
      DispatchQueue.main.async {
        guard !completed else { return }
        let items: [Any] = livePhoto != nil ? [livePhoto!] : [stillURL, videoURL]
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        guard let presenter = Self.topViewController() else {
          finishOnce(false)
          return
        }
        if let pop = vc.popoverPresentationController {
          pop.sourceView = presenter.view
          pop.sourceRect = originRect ?? CGRect(
            x: presenter.view.bounds.midX,
            y: presenter.view.bounds.midY,
            width: 1,
            height: 1
          )
        }
        presenter.present(vc, animated: true) { finishOnce(true) }
      }
    }
  }

  private static func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let root = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })?.rootViewController
    var top = root
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }
}
