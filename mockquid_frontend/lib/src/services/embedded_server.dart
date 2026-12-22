import 'dart:io';

import 'package:flutter/services.dart';

class EmbeddedServer {
  static String? _cachedPath;

  static Future<String> extract() async {
    if (_cachedPath != null) {
      return _cachedPath!;
    }
    final assetPath = _assetPathForPlatform();
    final fileName = _fileNameForPlatform();
    final data = await rootBundle.load(assetPath);
    final bytes = _asBytes(data);
    if (isPlaceholderBinary(bytes)) {
      throw StateError(
        'The embedded server for this platform was not built. '
        'Run scripts/build_embedded_server on this OS and rebuild the app.',
      );
    }
    final tempDir = await Directory.systemTemp.createTemp('mockquid_server_');
    final filePath = '${tempDir.path}${Platform.pathSeparator}$fileName';
    final file = File(filePath);
    await file.writeAsBytes(bytes);
    if (!Platform.isWindows) {
      await Process.run('chmod', ['+x', filePath]);
    }
    _cachedPath = filePath;
    return filePath;
  }

  /// Marker written by `scripts/build_embedded_server.*` for platforms that
  /// cannot be built on the current machine.
  static const placeholderMarker = 'MOCKQUID_PLACEHOLDER';

  /// Whether [bytes] is a placeholder instead of a real server binary.
  static bool isPlaceholderBinary(List<int> bytes) {
    if (bytes.length < placeholderMarker.length) return false;
    return String.fromCharCodes(bytes.take(placeholderMarker.length)) ==
        placeholderMarker;
  }

  static String _assetPathForPlatform() {
    if (Platform.isMacOS) {
      return 'assets/server/macos/mockquid_server';
    }
    if (Platform.isWindows) {
      return 'assets/server/windows/mockquid_server.exe';
    }
    if (Platform.isLinux) {
      return 'assets/server/linux/mockquid_server';
    }
    throw UnsupportedError('Platform not supported');
  }

  static String _fileNameForPlatform() {
    return Platform.isWindows ? 'mockquid_server.exe' : 'mockquid_server';
  }

  static Uint8List _asBytes(ByteData data) {
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
}
