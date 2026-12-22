import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mockquid/src/services/embedded_server.dart';

void main() {
  group('EmbeddedServer.isPlaceholderBinary', () {
    test('detects placeholder written by the build scripts', () {
      final bytes = utf8.encode(
        'MOCKQUID_PLACEHOLDER: the windows server binary was not built.\n',
      );
      expect(EmbeddedServer.isPlaceholderBinary(bytes), isTrue);
    });

    test('accepts real executables', () {
      // ELF and Mach-O magic numbers.
      expect(
        EmbeddedServer.isPlaceholderBinary([0x7f, 0x45, 0x4c, 0x46, 0, 0]),
        isFalse,
      );
      expect(
        EmbeddedServer.isPlaceholderBinary([0xcf, 0xfa, 0xed, 0xfe]),
        isFalse,
      );
      expect(EmbeddedServer.isPlaceholderBinary(const []), isFalse);
    });
  });
}
