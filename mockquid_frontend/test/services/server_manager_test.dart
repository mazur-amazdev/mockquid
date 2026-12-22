import 'package:flutter_test/flutter_test.dart';
import 'package:mockquid/src/services/server_manager.dart';

void main() {
  group('RunningProcessInfo.fromJson / toJson', () {
    test('roundtrip preserves all fields', () {
      const info = RunningProcessInfo(
        projectId: 'proj-1',
        pid: 12345,
        port: '8080',
      );

      final decoded = RunningProcessInfo.fromJson(info.toJson());

      expect(decoded.projectId, info.projectId);
      expect(decoded.pid, info.pid);
      expect(decoded.port, info.port);
    });

    test('toJson includes all keys', () {
      const info = RunningProcessInfo(projectId: 'p', pid: 1, port: '9000');
      final json = info.toJson();
      expect(json.keys, containsAll(['projectId', 'pid', 'port']));
    });

    test('fromJson uses defaults for missing fields', () {
      final info = RunningProcessInfo.fromJson({});
      expect(info.projectId, 'unknown');
      expect(info.pid, -1);
      expect(info.port, '');
    });

    test('fromJson converts numeric pid correctly', () {
      final info = RunningProcessInfo.fromJson({
        'projectId': 'x',
        'pid': 99999,
        'port': '1234',
      });
      expect(info.pid, 99999);
    });

    test('fromJson coerces string values via toString()', () {
      final info = RunningProcessInfo.fromJson({
        'projectId': 42,
        'pid': 1,
        'port': 8080,
      });
      expect(info.projectId, '42');
      expect(info.port, '8080');
    });
  });

  group('TerminationResult', () {
    test('stores killed and failed counts', () {
      const result = TerminationResult(killed: 3, failed: 1);
      expect(result.killed, 3);
      expect(result.failed, 1);
    });

    test('zero counts are valid', () {
      const result = TerminationResult(killed: 0, failed: 0);
      expect(result.killed, 0);
      expect(result.failed, 0);
    });
  });

  group('ServerManager singleton', () {
    test('instance is the same object on repeated access', () {
      expect(ServerManager.instance, same(ServerManager.instance));
    });

    test('isRunning reflects whether any processes are tracked', () {
      // Fresh singleton should have no processes running in a test environment.
      // (No processes are actually started in unit tests.)
      expect(ServerManager.instance.isRunning, isFalse);
    });

    test('isRunningFor returns false for unknown project', () {
      expect(ServerManager.instance.isRunningFor('nonexistent'), isFalse);
    });

    test('portFor returns null for unknown project', () {
      expect(ServerManager.instance.portFor('nonexistent'), isNull);
    });

    test('runningProjectIds is initially empty', () {
      expect(ServerManager.instance.runningProjectIds, isEmpty);
    });
  });
}
