package com.JikaiChen.album_viewer

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
  private val executor = Executors.newSingleThreadExecutor()
  private val mainHandler = Handler(Looper.getMainLooper())

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(
      flutterEngine.dartExecutor.binaryMessenger,
      "com.jikaichen.album_viewer/live_photo_composer"
    ).setMethodCallHandler { call, result ->
      when (call.method) {
        "composeLivePhoto" -> {
          val stillPath = call.argument<String>("stillPath")
          val basePngPath = call.argument<String>("basePngPath") ?: stillPath
          val outputVideoPath = call.argument<String>("outputVideoPath")
          @Suppress("UNCHECKED_CAST")
          val slots = call.argument<List<Map<String, Any?>>>("slots")
          if (stillPath == null || basePngPath == null || outputVideoPath == null || slots == null) {
            result.error("INVALID_ARGS", "Missing arguments", null)
            return@setMethodCallHandler
          }
          executor.execute {
            try {
              val output = LivePhotoComposer.composeVideo(stillPath, basePngPath, outputVideoPath, slots)
              mainHandler.post { result.success(output) }
            } catch (e: Throwable) {
              mainHandler.post { result.error("COMPOSE_FAILED", e.message, null) }
            }
          }
        }
        else -> result.notImplemented()
      }
    }
  }
}
