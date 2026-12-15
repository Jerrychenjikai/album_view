import 'dart:io' show Platform;

import 'android_image_loader.dart' as android_loader;
import 'image_loader.dart';
import 'ios_image_loader.dart' as ios_loader;
import 'macos_image_loader.dart' as macos_loader;
import 'windows_image_loader.dart' as windows_loader;

/// Selects the appropriate [ImageLoader] for the current runtime platform so
/// `lib/main.dart` does not need manual import edits when switching targets.
ImageLoader createPlatformImageLoader() {
  if (Platform.isMacOS) return const macos_loader.PlatformImageLoader();
  if (Platform.isWindows) return const windows_loader.PlatformImageLoader();
  if (Platform.isIOS) return const ios_loader.PlatformImageLoader();
  if (Platform.isAndroid) return const android_loader.PlatformImageLoader();
  return const windows_loader.PlatformImageLoader();
}
