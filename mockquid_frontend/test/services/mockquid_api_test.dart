import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mockquid/src/services/mockquid_api.dart';

// Runs [fn] with a mock HTTP client injected as the default client.
Future<T> _withClient<T>(MockClient client, Future<T> Function() fn) {
  return http.runWithClient(fn, () => client);
}

void main() {
  const baseUrl = 'http://localhost:8080';

  group('MockquidApi.loadSpec()', () {
    test('sends POST to /__admin/spec with JSON body', () async {
      http.Request? captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response('{}', 200);
      });

      await _withClient(client, () async {
        await MockquidApi(baseUrl).loadSpec({'source': 'raw', 'value': 'spec'});
      });

      expect(captured?.method, 'POST');
      expect(captured?.url.path, '/__admin/spec');
      final body = jsonDecode(captured!.body) as Map;
      expect(body['source'], 'raw');
      expect(body['value'], 'spec');
    });

    test('throws on non-2xx response', () async {
      final client = MockClient((_) async => http.Response('error', 400));
      expect(
        () => _withClient(client, () => MockquidApi(baseUrl).loadSpec({})),
        throwsException,
      );
    });
  });

  group('MockquidApi.fetchRoutes()', () {
    test('returns parsed routes on 200', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'routes': [
              {
                'key': 'getUser',
                'method': 'GET',
                'pathTemplate': '/users/{id}',
                'responses': [200, 404],
                'responseSchemas': {'200': {}},
              },
            ],
          }),
          200,
        ),
      );

      final routes = await _withClient(
        client,
        () => MockquidApi(baseUrl).fetchRoutes(),
      );

      expect(routes.length, 1);
      expect(routes.first.key, 'getUser');
      expect(routes.first.method, 'GET');
      expect(routes.first.pathTemplate, '/users/{id}');
      expect(routes.first.responses, [200, 404]);
    });

    test('returns empty list on non-200', () async {
      final client = MockClient((_) async => http.Response('', 503));
      final routes = await _withClient(
        client,
        () => MockquidApi(baseUrl).fetchRoutes(),
      );
      expect(routes, isEmpty);
    });

    test('returns empty list when response has no routes key', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode({'other': []}), 200),
      );
      final routes = await _withClient(
        client,
        () => MockquidApi(baseUrl).fetchRoutes(),
      );
      expect(routes, isEmpty);
    });

    test('returns empty list when routes is not a list', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode({'routes': 'bad'}), 200),
      );
      final routes = await _withClient(
        client,
        () => MockquidApi(baseUrl).fetchRoutes(),
      );
      expect(routes, isEmpty);
    });
  });

  group('MockquidApi.fetchState()', () {
    test('returns raw response body', () async {
      const body = '{"running":true,"routeCount":5}';
      final client = MockClient((_) async => http.Response(body, 200));

      final state = await _withClient(
        client,
        () => MockquidApi(baseUrl).fetchState(),
      );

      expect(state, body);
    });

    test('sends GET to /__admin/state', () async {
      http.Request? captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response('{}', 200);
      });

      await _withClient(client, () => MockquidApi(baseUrl).fetchState());

      expect(captured?.method, 'GET');
      expect(captured?.url.path, '/__admin/state');
    });

    test('throws on non-200 response', () async {
      final client = MockClient((_) async => http.Response('error', 503));
      expect(
        () => _withClient(client, () => MockquidApi(baseUrl).fetchState()),
        throwsException,
      );
    });
  });

  group('MockquidApi.fetchModels()', () {
    test('returns parsed models on 200', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'models': [
              {
                'name': 'User',
                'schema': {'type': 'object'},
                'override': {'role': 'admin'},
              },
            ],
          }),
          200,
        ),
      );

      final models = await _withClient(
        client,
        () => MockquidApi(baseUrl).fetchModels(),
      );

      expect(models.length, 1);
      expect(models.first.name, 'User');
      expect(models.first.schema['type'], 'object');
      expect(models.first.overrideValues['role'], 'admin');
    });

    test('returns empty list on non-200', () async {
      final client = MockClient((_) async => http.Response('', 404));
      final models = await _withClient(
        client,
        () => MockquidApi(baseUrl).fetchModels(),
      );
      expect(models, isEmpty);
    });

    test('returns empty list when models key is missing', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode({}), 200),
      );
      final models = await _withClient(
        client,
        () => MockquidApi(baseUrl).fetchModels(),
      );
      expect(models, isEmpty);
    });
  });

  group('MockquidApi.updateRouteRules()', () {
    test('sends PUT to correct route-specific URL', () async {
      http.Request? captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response('{}', 200);
      });

      await _withClient(client, () async {
        await MockquidApi(
          baseUrl,
        ).updateRouteRules('getUser', {'fixedDelayMs': 300});
      });

      expect(captured?.method, 'PUT');
      expect(captured?.url.path, '/__admin/rules/route/getUser');
      final body = jsonDecode(captured!.body) as Map;
      expect(body['fixedDelayMs'], 300);
    });

    test('throws on non-2xx response', () async {
      final client = MockClient((_) async => http.Response('error', 500));
      expect(
        () => _withClient(
          client,
          () => MockquidApi(baseUrl).updateRouteRules('getUser', {}),
        ),
        throwsException,
      );
    });
  });

  group('MockquidApi.updateModelOverride()', () {
    test('sends PUT to correct model override URL', () async {
      http.Request? captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response('{}', 200);
      });

      await _withClient(client, () async {
        await MockquidApi(
          baseUrl,
        ).updateModelOverride('User', {'role': 'admin', 'verified': true});
      });

      expect(captured?.method, 'PUT');
      expect(captured?.url.path, '/__admin/models/User/override');
      final body = jsonDecode(captured!.body) as Map;
      expect(body['role'], 'admin');
      expect(body['verified'], true);
    });

    test('throws on non-2xx response', () async {
      final client = MockClient((_) async => http.Response('error', 422));
      expect(
        () => _withClient(
          client,
          () => MockquidApi(baseUrl).updateModelOverride('User', {}),
        ),
        throwsException,
      );
    });
  });
}
