import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart';
import 'package:test/test.dart';

void main() {
  late String host;
  late Process p;

  setUp(() async {
    // Pick a free port so the tests don't clash with anything on 8080.
    final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = probe.port;
    await probe.close();
    host = 'http://127.0.0.1:$port';
    p = await Process.start(
      'dart',
      ['run', 'bin/server.dart'],
      environment: {'PORT': '$port'},
    );
    // Wait for server to start and print to stdout.
    await p.stdout.first;
  });

  tearDown(() => p.kill());

  test('Load spec and respond', () async {
    final spec = '''
openapi: 3.0.0
info:
  title: Test API
  version: 1.0.0
paths:
  /hello:
    get:
      operationId: getHello
      responses:
        "200":
          description: ok
          content:
            application/json:
              schema:
                type: object
                properties:
                  message:
                    type: string
''';

    final loadResponse = await post(
      Uri.parse('$host/__admin/spec'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode({'source': 'raw', 'value': spec}),
    );
    expect(loadResponse.statusCode, 200);

    final response = await get(Uri.parse('$host/hello'));
    expect(response.statusCode, 200);
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    expect(payload.containsKey('message'), isTrue);
  });

  test('404', () async {
    final response = await get(Uri.parse('$host/unknown'));
    expect(response.statusCode, 404);
  });

  group('Config endpoint', () {
    // Spec with a User component schema and a route referencing it.
    // The 500 response is required for failureRate tests.
    const specWithUser = '''
openapi: 3.0.0
info:
  title: Test API
  version: 1.0.0
paths:
  /users:
    get:
      operationId: listUsers
      responses:
        "200":
          description: ok
          content:
            application/json:
              schema:
                \$ref: '#/components/schemas/User'
        "500":
          description: error
          content:
            application/json:
              schema:
                type: object
components:
  schemas:
    User:
      type: object
      properties:
        name:
          type: string
        email:
          type: string
''';

    Future<void> loadSpec(String spec) async {
      final res = await post(
        Uri.parse('$host/__admin/spec'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'source': 'raw', 'value': spec}),
      );
      expect(res.statusCode, 200);
    }

    Future<Response> loadConfig(Map<String, dynamic> config) {
      return post(
        Uri.parse('$host/__admin/config'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'source': 'raw', 'value': jsonEncode(config)}),
      );
    }

    test('returns 200 and applies raw config', () async {
      final res = await loadConfig({});
      expect(res.statusCode, 200);
      expect(jsonDecode(res.body)['status'], 'ok');
    });

    test('returns 400 for missing source or value', () async {
      final res = await post(
        Uri.parse('$host/__admin/config'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({'source': 'raw'}), // missing value
      );
      expect(res.statusCode, 400);
    });

    test('routeRules forceStatus overrides response code', () async {
      await loadSpec(specWithUser);
      // Route key matches operationId defined in the spec.
      await loadConfig({
        'routeRules': {
          'listUsers': {'forceStatus': 404},
        },
      });

      final res = await get(Uri.parse('$host/users'));
      expect(res.statusCode, 404);
    });

    test('routeRules forceStatus by method+path key', () async {
      // Spec without operationId so key is "GET /items".
      const spec = '''
openapi: 3.0.0
info:
  title: Test API
  version: 1.0.0
paths:
  /items:
    get:
      responses:
        "200":
          description: ok
          content:
            application/json:
              schema:
                type: object
''';
      await loadSpec(spec);
      await loadConfig({
        'routeRules': {
          'GET /items': {'forceStatus': 422},
        },
      });

      final res = await get(Uri.parse('$host/items'));
      expect(res.statusCode, 422);
    });

    test('modelOverrides replace generated field values', () async {
      await loadSpec(specWithUser);
      await loadConfig({
        'modelOverrides': {
          'User': {'name': 'Jane Doe', 'email': 'jane@example.com'},
        },
      });

      final res = await get(Uri.parse('$host/users'));
      expect(res.statusCode, 200);
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      expect(body['name'], 'Jane Doe');
      expect(body['email'], 'jane@example.com');
    });

    test('globalRules failureRate of 1.0 forces error status', () async {
      await loadSpec(specWithUser);
      await loadConfig({
        'globalRules': {'failureRate': 1.0},
      });

      final res = await get(Uri.parse('$host/users'));
      expect(res.statusCode, 500);
    });

    test('globalRules fixedDelayMs delays response', () async {
      await loadSpec(specWithUser);
      await loadConfig({
        'globalRules': {'fixedDelayMs': 300},
      });

      final before = DateTime.now();
      await get(Uri.parse('$host/users'));
      final elapsed = DateTime.now().difference(before).inMilliseconds;
      expect(elapsed, greaterThan(250));
    });

    test('config loaded from file applies correctly', () async {
      final tempFile = File(
        '${Directory.systemTemp.path}/mockquid_test_config.json',
      );
      await tempFile.writeAsString(
        jsonEncode({
          'routeRules': {
            'listUsers': {'forceStatus': 418},
          },
        }),
      );

      try {
        await loadSpec(specWithUser);
        final configRes = await post(
          Uri.parse('$host/__admin/config'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({'source': 'file', 'value': tempFile.path}),
        );
        expect(configRes.statusCode, 200);

        final res = await get(Uri.parse('$host/users'));
        expect(res.statusCode, 418);
      } finally {
        await tempFile.delete();
      }
    });

    test(
      'partial config with only modelOverrides does not affect status',
      () async {
        await loadSpec(specWithUser);
        await loadConfig({
          'modelOverrides': {
            'User': {'name': 'Partial'},
          },
        });

        final res = await get(Uri.parse('$host/users'));
        expect(res.statusCode, 200);
      },
    );

    test('routeRules override takes precedence over globalRules', () async {
      await loadSpec(specWithUser);
      // Global forces 500, but route explicitly forces 200.
      await loadConfig({
        'globalRules': {'forceStatus': 500},
        'routeRules': {
          'listUsers': {'forceStatus': 200},
        },
      });

      final res = await get(Uri.parse('$host/users'));
      expect(res.statusCode, 200);
    });
  });
}
