import 'package:flutter_test/flutter_test.dart';
import 'package:mockquid/src/models/project.dart';

void main() {
  group('ProjectModel.empty()', () {
    test('sets id and name from arguments', () {
      final p = ProjectModel.empty(id: 'abc', name: 'My Project');
      expect(p.id, 'abc');
      expect(p.name, 'My Project');
    });

    test('defaults to port 8080 and specSource file', () {
      final p = ProjectModel.empty(id: '1', name: 'x');
      expect(p.port, '8080');
      expect(p.specSource, 'file');
    });

    test('starts with empty maps and strings', () {
      final p = ProjectModel.empty(id: '1', name: 'x');
      expect(p.specValue, '');
      expect(p.urlHeaders, isEmpty);
      expect(p.globalRules, isEmpty);
      expect(p.routeRules, isEmpty);
      expect(p.modelOverrides, isEmpty);
      expect(p.configRepoPath, '');
      expect(p.configRemoteUrl, '');
    });

    test('createdAt is a valid ISO 8601 UTC string', () {
      final p = ProjectModel.empty(id: '1', name: 'x');
      expect(() => DateTime.parse(p.createdAt), returnsNormally);
    });
  });

  group('ProjectModel toJson / fromJson', () {
    test('roundtrip preserves all fields', () {
      final original = ProjectModel(
        id: 'id-1',
        name: 'Test',
        createdAt: '2024-01-01T00:00:00.000Z',
        port: '9090',
        specSource: 'url',
        specValue: 'https://example.com/openapi.yaml',
        urlHeaders: {'Authorization': 'Bearer token'},
        globalRules: {'fixedDelayMs': 200},
        routeRules: {
          'getUser': {'forceStatus': 404},
        },
        modelOverrides: {
          'User': {'role': 'admin'},
        },
        configRepoPath: '/tmp/config.json',
        configRemoteUrl: 'https://example.com/config.json',
      );

      final decoded = ProjectModel.fromJson(original.toJson());

      expect(decoded.id, original.id);
      expect(decoded.name, original.name);
      expect(decoded.createdAt, original.createdAt);
      expect(decoded.port, original.port);
      expect(decoded.specSource, original.specSource);
      expect(decoded.specValue, original.specValue);
      expect(decoded.urlHeaders, original.urlHeaders);
      expect(decoded.globalRules, original.globalRules);
      expect(decoded.routeRules, original.routeRules);
      expect(decoded.modelOverrides, original.modelOverrides);
      expect(decoded.configRepoPath, original.configRepoPath);
      expect(decoded.configRemoteUrl, original.configRemoteUrl);
    });

    test('fromJson uses defaults for missing fields', () {
      final p = ProjectModel.fromJson({'id': 'x'});
      expect(p.name, 'Untitled');
      expect(p.port, '8080');
      expect(p.specSource, 'file');
      expect(p.specValue, '');
      expect(p.urlHeaders, isEmpty);
      expect(p.globalRules, isEmpty);
      expect(p.routeRules, isEmpty);
      expect(p.modelOverrides, isEmpty);
    });

    test('fromJson handles empty map', () {
      expect(() => ProjectModel.fromJson({}), returnsNormally);
    });

    test('toJson includes all keys', () {
      final json = ProjectModel.empty(id: '1', name: 'x').toJson();
      expect(
        json.keys,
        containsAll([
          'id',
          'name',
          'createdAt',
          'port',
          'specSource',
          'specValue',
          'urlHeaders',
          'globalRules',
          'routeRules',
          'modelOverrides',
          'configRepoPath',
          'configRemoteUrl',
        ]),
      );
    });
  });

  group('ProjectModel.copyWith()', () {
    late ProjectModel base;

    setUp(() {
      base = ProjectModel.empty(id: 'base', name: 'Base');
    });

    test('returns a new instance with updated name', () {
      final updated = base.copyWith(name: 'Updated');
      expect(updated.name, 'Updated');
      expect(updated.id, base.id);
    });

    test('preserves unchanged fields', () {
      final updated = base.copyWith(port: '9000');
      expect(updated.port, '9000');
      expect(updated.name, base.name);
      expect(updated.specSource, base.specSource);
    });

    test('does not mutate the original', () {
      base.copyWith(name: 'Changed');
      expect(base.name, 'Base');
    });

    test('copyWith with all fields', () {
      final updated = base.copyWith(
        name: 'New',
        port: '1234',
        specSource: 'raw',
        specValue: 'content',
        urlHeaders: {'X-Key': 'val'},
        globalRules: {'fixedDelayMs': 100},
        routeRules: {'op': {}},
        modelOverrides: {
          'Model': {'field': 'value'},
        },
        configRepoPath: '/path',
        configRemoteUrl: 'https://url',
      );
      expect(updated.name, 'New');
      expect(updated.port, '1234');
      expect(updated.specSource, 'raw');
      expect(updated.specValue, 'content');
      expect(updated.urlHeaders, {'X-Key': 'val'});
      expect(updated.globalRules['fixedDelayMs'], 100);
      expect(updated.routeRules, contains('op'));
      expect(updated.modelOverrides['Model']?['field'], 'value');
      expect(updated.configRepoPath, '/path');
      expect(updated.configRemoteUrl, 'https://url');
    });
  });
}
