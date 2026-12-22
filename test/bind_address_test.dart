import 'dart:io';

import 'package:mockquid_server/mockquid_server.dart';
import 'package:test/test.dart';

void main() {
  group('resolveBindHost', () {
    test('defaults to IPv4 loopback', () {
      expect(resolveBindHost({}), InternetAddress.loopbackIPv4);
      expect(resolveBindHost({'HOST': '  '}), InternetAddress.loopbackIPv4);
      expect(isLoopbackHost(resolveBindHost({})), isTrue);
    });

    test('localhost maps to IPv4 loopback', () {
      expect(
        resolveBindHost({'HOST': 'localhost'}),
        InternetAddress.loopbackIPv4,
      );
    });

    test('IP literals are parsed', () {
      final any = resolveBindHost({'HOST': '0.0.0.0'});
      expect(any, InternetAddress.anyIPv4);
      expect(isLoopbackHost(any), isFalse);
      expect(isLoopbackHost(resolveBindHost({'HOST': '::1'})), isTrue);
    });

    test('host names are passed through', () {
      expect(resolveBindHost({'HOST': 'mock.internal'}), 'mock.internal');
      expect(isLoopbackHost('mock.internal'), isFalse);
    });
  });

  test(
    'server is not reachable on a non-loopback address by default',
    () async {
      final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = probe.port;
      await probe.close();
      final process = await Process.start(
        'dart',
        ['run', 'bin/server.dart'],
        environment: {'PORT': '$port'},
      );
      addTearDown(process.kill);
      final firstLine = await process.stdout
          .transform(const SystemEncoding().decoder)
          .first;
      expect(firstLine, contains('127.0.0.1:$port'));

      // Reachable via loopback…
      final local = await Socket.connect(InternetAddress.loopbackIPv4, port);
      await local.close();

      // …but not via a LAN address of this machine, if it has one.
      final lan = (await NetworkInterface.list(
        type: InternetAddressType.IPv4,
      )).expand((i) => i.addresses).where((a) => !a.isLoopback).firstOrNull;
      if (lan == null) {
        markTestSkipped('No non-loopback IPv4 address available.');
        return;
      }
      await expectLater(
        Socket.connect(lan, port, timeout: const Duration(seconds: 2)),
        throwsA(isA<SocketException>()),
      );
    },
  );
}
