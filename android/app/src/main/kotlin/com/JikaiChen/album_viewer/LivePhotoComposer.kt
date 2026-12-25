package com.JikaiChen.album_viewer

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PointF
import android.graphics.RectF
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import java.io.File
import java.nio.ByteBuffer
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Native Android Live Photo (Motion Photo) video composer for share cards.
 *
 * Mirrors the exact layered composition and slot geometry defined in Dart:
 * - `lib/share/share_card.dart`
 * - `lib/share/share_layout_slots.dart` (`SharePhotoSlot`, including `quad` for `frames`)
 * - `lib/share/share_live_layers.dart` (`composeShareCardLayers`: `basePng` + per-slot `overlayPng`)
 * - `lib/share/share_live_photo_composer.dart` (`ShareLivePhotoComposer`, `packAndroidMotionPhoto`)
 * - Share templates:
 *   `lib/share/share_desk.dart`, `lib/share/share_board.dart`,
 *   `lib/share/share_gallery.dart`, `lib/share/share_album.dart`,
 *   `lib/share/share_frames.dart`, `lib/share/share_film.dart`,
 *   `lib/share/share_polaroid.dart`, `lib/share/share_newspaper.dart`,
 *   `lib/share/share_collage.dart`, `lib/share/share_print.dart`
 */
object LivePhotoComposer {
  data class Slot(
    val centerX: Float,
    val centerY: Float,
    val width: Float,
    val height: Float,
    val rotationRad: Float,
    val zOrder: Int,
    val cornerRadius: Float,
    val videoPath: String,
    val overlayPngPath: String?,
    val includeAudio: Boolean,
    val grayscale: Boolean,
    /** Optional 4-point normalized quad `[tl, tr, br, bl]` for `lib/share/share_frames.dart`. */
    val quad: List<PointF>?
  )

  fun composeVideo(
    stillPath: String,
    basePngPath: String,
    outputVideoPath: String,
    rawSlots: List<Map<String, Any?>>
  ): Map<String, String> {
    val slots = rawSlots.mapNotNull { map ->
      val path = map["videoPath"] as? String ?: return@mapNotNull null
      @Suppress("UNCHECKED_CAST")
      val rawQuad = map["quad"] as? List<Map<String, Any?>>
      val quad = if (rawQuad != null && rawQuad.size == 4) {
        rawQuad.map { pt ->
          PointF(
            (pt["x"] as? Number)?.toFloat() ?: 0f,
            (pt["y"] as? Number)?.toFloat() ?: 0f
          )
        }
      } else {
        null
      }
      Slot(
        centerX = (map["centerX"] as? Number)?.toFloat() ?: 0.5f,
        centerY = (map["centerY"] as? Number)?.toFloat() ?: 0.5f,
        width = (map["width"] as? Number)?.toFloat() ?: 0.3f,
        height = (map["height"] as? Number)?.toFloat() ?: 0.3f,
        rotationRad = (map["rotation"] as? Number)?.toFloat() ?: 0f,
        zOrder = (map["zOrder"] as? Number)?.toInt() ?: 0,
        cornerRadius = (map["cornerRadius"] as? Number)?.toFloat() ?: 0f,
        videoPath = path,
        overlayPngPath = map["overlayPngPath"] as? String,
        includeAudio = (map["includeAudio"] as? Boolean) ?: true,
        grayscale = (map["grayscale"] as? Boolean) ?: false,
        quad = quad
      )
    }.sortedBy { it.zOrder }

    val baseBitmapRaw = BitmapFactory.decodeFile(basePngPath)
      ?: BitmapFactory.decodeFile(stillPath)
      ?: throw IllegalStateException("Cannot decode base image: $basePngPath")

    val maxSide = 1280f
    val scale = min(1f, maxSide / max(baseBitmapRaw.width, baseBitmapRaw.height).toFloat())
    val outW = max(16, (baseBitmapRaw.width * scale).roundToInt() and 0xFFFFFFF0.toInt())
    val outH = max(16, (baseBitmapRaw.height * scale).roundToInt() and 0xFFFFFFF0.toInt())
    val baseBitmap = Bitmap.createScaledBitmap(baseBitmapRaw, outW, outH, true)
    if (baseBitmap != baseBitmapRaw) baseBitmapRaw.recycle()

    data class PreparedSlot(
      val slot: Slot,
      val retriever: MediaMetadataRetriever,
      val overlay: Bitmap?,
      var lastFrame: Bitmap? = null
    )

    val prepared = mutableListOf<PreparedSlot>()
    var maxDurationMs = 1500L
    for (slot in slots) {
      val retriever = MediaMetadataRetriever()
      var overlay: Bitmap? = null
      try {
        retriever.setDataSource(slot.videoPath)
        val dur = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
        if (dur > maxDurationMs) maxDurationMs = dur
        val ovPath = slot.overlayPngPath
        if (ovPath != null && File(ovPath).exists()) {
          val rawOv = BitmapFactory.decodeFile(ovPath)
          if (rawOv != null) {
            overlay = if (rawOv.width == outW && rawOv.height == outH) {
              rawOv
            } else {
              Bitmap.createScaledBitmap(rawOv, outW, outH, true).also { rawOv.recycle() }
            }
          }
        }
        prepared.add(PreparedSlot(slot, retriever, overlay))
      } catch (_: Throwable) {
        try { retriever.release() } catch (_: Throwable) {}
        overlay?.recycle()
      }
    }
    maxDurationMs = min(maxDurationMs, 6000L)

    val outFile = File(outputVideoPath)
    if (outFile.exists()) outFile.delete()

    val fps = 24
    val frameDurationUs = 1_000_000L / fps
    val totalFrames = max(1, ((maxDurationMs * fps) / 1000L).toInt())

    val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, outW, outH).apply {
      setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
      setInteger(MediaFormat.KEY_BIT_RATE, 5_000_000)
      setInteger(MediaFormat.KEY_FRAME_RATE, fps)
      setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
    }

    val encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
    val muxer = MediaMuxer(outputVideoPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    var trackIndex = -1
    var audioTrackIndex = -1
    var muxerStarted = false
    val bufferInfo = MediaCodec.BufferInfo()
    val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)

    // Optional MP4-compatible AAC audio extractor for the first slot with `includeAudio == true`.
    var audioExtractor: MediaExtractor? = null
    var audioFormat: MediaFormat? = null
    for (slot in slots) {
      if (!slot.includeAudio) continue
      val ext = MediaExtractor()
      try {
        ext.setDataSource(slot.videoPath)
        var found = false
        for (i in 0 until ext.trackCount) {
          val fmt = ext.getTrackFormat(i)
          val mime = fmt.getString(MediaFormat.KEY_MIME) ?: ""
          if (mime == MediaFormat.MIMETYPE_AUDIO_AAC) {
            ext.selectTrack(i)
            audioExtractor = ext
            audioFormat = fmt
            found = true
            break
          }
        }
        if (found) break else ext.release()
      } catch (_: Throwable) {
        try { ext.release() } catch (_: Throwable) {}
      }
    }

    var inputSurface: android.view.Surface? = null
    try {
      encoder.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
      val surface = encoder.createInputSurface()
      inputSurface = surface
      encoder.start()

      var writtenVideoFrames = 0L

      fun drain(endOfStream: Boolean) {
        if (endOfStream) encoder.signalEndOfInputStream()
        var eosRetries = 0
        while (true) {
          val index = encoder.dequeueOutputBuffer(bufferInfo, if (endOfStream) 10_000L else 0L)
          if (index == MediaCodec.INFO_TRY_AGAIN_LATER) {
            if (!endOfStream) break
            eosRetries += 1
            if (eosRetries >= 200) break
          } else if (index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
            if (!muxerStarted) {
              trackIndex = muxer.addTrack(encoder.outputFormat)
              audioFormat?.let { fmt ->
                try {
                  audioTrackIndex = muxer.addTrack(fmt)
                } catch (_: Throwable) {
                  audioTrackIndex = -1
                }
              }
              muxer.start()
              muxerStarted = true
            }
          } else if (index >= 0) {
            eosRetries = 0
            val encoded = encoder.getOutputBuffer(index)
            if (encoded != null && bufferInfo.size > 0 && muxerStarted &&
              (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0
            ) {
              encoded.position(bufferInfo.offset)
              encoded.limit(bufferInfo.offset + bufferInfo.size)
              bufferInfo.presentationTimeUs = writtenVideoFrames * frameDurationUs
              writtenVideoFrames += 1
              muxer.writeSampleData(trackIndex, encoded, bufferInfo)
            }
            encoder.releaseOutputBuffer(index, false)
            if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) break
          }
        }
      }

      for (frameIdx in 0 until totalFrames) {
        val timeUs = frameIdx * frameDurationUs
        val canvas: Canvas = surface.lockCanvas(null)
        try {
          canvas.drawBitmap(baseBitmap, 0f, 0f, paint)
          // Render in exact Dart zOrder: video_k -> overlay_k (borders, shadows, pins, stickers, upper cards).
          for (item in prepared) {
            val fetched = item.retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST)
            if (fetched != null) {
              item.lastFrame?.recycle()
              item.lastFrame = fetched
            }
            val frame = item.lastFrame
            if (frame != null) {
              drawVideoFrame(canvas, frame, item.slot, outW.toFloat(), outH.toFloat(), paint)
            }
            item.overlay?.let { ov -> canvas.drawBitmap(ov, 0f, 0f, paint) }
          }
        } finally {
          surface.unlockCanvasAndPost(canvas)
        }
        drain(false)
      }
      drain(true)
      if (muxerStarted && audioTrackIndex >= 0 && audioExtractor != null) {
        val maxAudioUs = maxDurationMs * 1000L
        val audioBuf = ByteBuffer.allocate(256 * 1024)
        val audioInfo = MediaCodec.BufferInfo()
        var lastAudioPtsUs = -1L
        while (true) {
          val sampleSize = audioExtractor.readSampleData(audioBuf, 0)
          if (sampleSize < 0) break
          val ptsUs = audioExtractor.sampleTime
          if (ptsUs < 0 || ptsUs > maxAudioUs) break
          if (ptsUs < lastAudioPtsUs) {
            audioExtractor.advance()
            continue
          }
          lastAudioPtsUs = ptsUs
          audioInfo.offset = 0
          audioInfo.size = sampleSize
          audioInfo.presentationTimeUs = ptsUs
          audioInfo.flags = if ((audioExtractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
            MediaCodec.BUFFER_FLAG_KEY_FRAME
          } else {
            0
          }
          muxer.writeSampleData(audioTrackIndex, audioBuf, audioInfo)
          audioExtractor.advance()
        }
      }
    } finally {
      try { inputSurface?.release() } catch (_: Throwable) {}
      try { audioExtractor?.release() } catch (_: Throwable) {}
      baseBitmap.recycle()
      for (item in prepared) {
        try { item.retriever.release() } catch (_: Throwable) {}
        item.lastFrame?.recycle()
        item.overlay?.recycle()
      }
      try { encoder.stop() } catch (_: Throwable) {}
      try { encoder.release() } catch (_: Throwable) {}
      if (muxerStarted) {
        try { muxer.stop() } catch (_: Throwable) {}
      }
      try { muxer.release() } catch (_: Throwable) {}
    }

    return mapOf("stillPath" to stillPath, "videoPath" to outputVideoPath)
  }

  /**
   * Draws a single video frame into its slot window, supporting both:
   * - 4-point irregular quadrilateral perspective warp (`lib/share/share_frames.dart`)
   * - Rotated rectangular window (`share_desk.dart`, `share_board.dart`, `share_gallery.dart`,
   *   `share_album.dart`, `share_film.dart`, `share_polaroid.dart`).
   */
  private fun drawVideoFrame(
    canvas: Canvas,
    frame: Bitmap,
    slot: Slot,
    outW: Float,
    outH: Float,
    paint: Paint
  ) {
    val drawPaint = if (slot.grayscale) {
      Paint(paint).apply {
        colorFilter = ColorMatrixColorFilter(ColorMatrix().apply { setSaturation(0f) })
      }
    } else {
      paint
    }
    val quad = slot.quad
    if (quad != null && quad.size == 4) {
      val tlX = quad[0].x * outW
      val tlY = quad[0].y * outH
      val trX = quad[1].x * outW
      val trY = quad[1].y * outH
      val brX = quad[2].x * outW
      val brY = quad[2].y * outH
      val blX = quad[3].x * outW
      val blY = quad[3].y * outH

      val destW = hypot((trX - tlX).toDouble(), (trY - tlY).toDouble()).toFloat()
      val destH = hypot((blX - tlX).toDouble(), (blY - tlY).toDouble()).toFloat()
      if (destW <= 0f || destH <= 0f) return

      val fw = frame.width.toFloat()
      val fh = frame.height.toFloat()
      val cover = max(destW / fw, destH / fh)
      val cropW = destW / cover
      val cropH = destH / cover
      val sx = (fw - cropW) / 2f
      val sy = (fh - cropH) / 2f

      val srcPts = floatArrayOf(
        sx, sy,
        sx + cropW, sy,
        sx + cropW, sy + cropH,
        sx, sy + cropH
      )
      val dstPts = floatArrayOf(
        tlX, tlY,
        trX, trY,
        brX, brY,
        blX, blY
      )
      val matrix = Matrix()
      if (matrix.setPolyToPoly(srcPts, 0, dstPts, 0, 4)) {
        val clipPath = Path().apply {
          moveTo(tlX, tlY)
          lineTo(trX, trY)
          lineTo(brX, brY)
          lineTo(blX, blY)
          close()
        }
        canvas.save()
        canvas.clipPath(clipPath)
        canvas.drawBitmap(frame, matrix, drawPaint)
        canvas.restore()
        return
      }
    }

    val winW = slot.width * outW
    val winH = slot.height * outH
    val cx = slot.centerX * outW
    val cy = slot.centerY * outH
    val radius = slot.cornerRadius * outW

    canvas.save()
    canvas.translate(cx, cy)
    canvas.rotate(Math.toDegrees(slot.rotationRad.toDouble()).toFloat())
    val rect = RectF(-winW / 2f, -winH / 2f, winW / 2f, winH / 2f)
    if (radius > 0.5f) {
      val path = Path().apply { addRoundRect(rect, radius, radius, Path.Direction.CW) }
      canvas.clipPath(path)
    } else {
      canvas.clipRect(rect)
    }
    val fillScale = max(winW / frame.width.toFloat(), winH / frame.height.toFloat())
    val matrix = Matrix().apply {
      postTranslate(-frame.width / 2f, -frame.height / 2f)
      postScale(fillScale, fillScale)
    }
    canvas.drawBitmap(frame, matrix, drawPaint)
    canvas.restore()
  }
}
