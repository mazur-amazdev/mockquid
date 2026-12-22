import 'dart:convert';

import 'package:mockquid_server/mockquid_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// In-process tests: requests go straight to the router handler, no socket.
void main() {
  late Handler handler;

  Future<Response> send(String method, String path, {Object? body}) async {
    return await handler(
      Request(
        method,
        Uri.parse('http://localhost$path'),
        body: body == null ? null : (body is String ? body : jsonEncode(body)),
      ),
    );
  }

  Future<dynamic> jsonBody(Response response) async =>
      jsonDecode(await response.readAsString());

  Future<void> loadSpec(Map<String, dynamic> spec) async {
    final res = await send(
      'POST',
      '/__admin/spec',
      body: {'source': 'raw', 'value': jsonEncode(spec)},
    );
    expect(res.statusCode, 200, reason: await res.readAsString());
  }

  Map<String, dynamic> jsonContent(Map<String, dynamic> schema) => {
    'description': 'ok',
    'content': {
      'application/json': {'schema': schema},
    },
  };

  Map<String, dynamic> spec({
    Map<String, dynamic> paths = const {},
    Map<String, dynamic> schemas = const {},
  }) => {
    'openapi': '3.0.0',
    'info': {'title': 'Test', 'version': '1.0.0'},
    'paths': paths,
    'components': {'schemas': schemas},
  };

  setUp(() {
    final controller = MockServerController(
      specRepository: OpenApiSpecRepository(),
      rules: RuleRepositoryInMemory(),
      generator: DataGenerator(),
      logger: Logger(),
    );
    handler = buildRouter(controller).call;
  });

  group('route matching', () {
    test('literal segment wins over path parameter declared earlier', () async {
      await loadSpec(
        spec(
          paths: {
            '/users/{id}': {
              'get': {
                'responses': {
                  '200': jsonContent({
                    'type': 'object',
                    'properties': {
                      'id': {'type': 'string'},
                    },
                  }),
                },
              },
            },
            '/users/me': {
              'get': {
                'responses': {
                  '200': jsonContent({
                    'type': 'object',
                    'properties': {
                      'me': {'type': 'boolean'},
                    },
                  }),
                },
              },
            },
          },
        ),
      );

      final me = await jsonBody(await send('GET', '/users/me'));
      expect((me as Map).keys, ['me']);

      final byId = await jsonBody(await send('GET', '/users/42'));
      expect((byId as Map).keys, ['id']);
    });

    test('routes listing keeps spec order', () async {
      await loadSpec(
        spec(
          paths: {
            '/a/{x}': {
              'get': {
                'responses': {
                  '200': jsonContent({'type': 'object'}),
                },
              },
            },
            '/a/b': {
              'get': {
                'responses': {
                  '200': jsonContent({'type': 'object'}),
                },
              },
            },
          },
        ),
      );
      final routes =
          (await jsonBody(await send('GET', '/__admin/routes')))['routes']
              as List;
      expect(routes.map((r) => r['pathTemplate']), ['/a/{x}', '/a/b']);
    });
  });

  group('schema composition', () {
    test('allOf merges properties of referenced and inline parts', () async {
      await loadSpec(
        spec(
          schemas: {
            'Base': {
              'type': 'object',
              'properties': {
                'id': {'type': 'integer'},
              },
            },
            'User': {
              'allOf': [
                {r'$ref': '#/components/schemas/Base'},
                {
                  'type': 'object',
                  'properties': {
                    'name': {'type': 'string'},
                  },
                },
              ],
            },
          },
          paths: {
            '/user': {
              'get': {
                'responses': {
                  '200': jsonContent({r'$ref': '#/components/schemas/User'}),
                },
              },
            },
          },
        ),
      );

      final body = await jsonBody(await send('GET', '/user')) as Map;
      expect(body['id'], isA<int>());
      expect(body['name'], isA<String>());
    });

    test('oneOf generates one of the variants', () async {
      await loadSpec(
        spec(
          schemas: {
            'Cat': {
              'type': 'object',
              'properties': {
                'meow': {'type': 'boolean'},
              },
            },
            'Dog': {
              'type': 'object',
              'properties': {
                'bark': {'type': 'boolean'},
              },
            },
          },
          paths: {
            '/pet': {
              'get': {
                'responses': {
                  '200': jsonContent({
                    'oneOf': [
                      {r'$ref': '#/components/schemas/Cat'},
                      {r'$ref': '#/components/schemas/Dog'},
                    ],
                  }),
                },
              },
            },
          },
        ),
      );

      final body = await jsonBody(await send('GET', '/pet')) as Map;
      expect(body.keys, anyOf(equals(['meow']), equals(['bark'])));
    });

    test('model override applies to allOf model', () async {
      await loadSpec(
        spec(
          schemas: {
            'Base': {
              'type': 'object',
              'properties': {
                'id': {'type': 'integer'},
              },
            },
            'User': {
              'allOf': [
                {r'$ref': '#/components/schemas/Base'},
                {
                  'type': 'object',
                  'properties': {
                    'name': {'type': 'string'},
                  },
                },
              ],
            },
          },
          paths: {
            '/user': {
              'get': {
                'responses': {
                  '200': jsonContent({r'$ref': '#/components/schemas/User'}),
                },
              },
            },
          },
        ),
      );
      final res = await send(
        'PUT',
        '/__admin/models/User/override',
        body: {'name': 'Ada'},
      );
      expect(res.statusCode, 200);

      final body = await jsonBody(await send('GET', '/user')) as Map;
      expect(body['name'], 'Ada');
      expect(body['id'], isA<int>());
    });
  });

  group('responses without body', () {
    setUp(() async {
      await loadSpec(
        spec(
          paths: {
            '/items/{id}': {
              'delete': {
                'responses': {
                  '204': {'description': 'deleted'},
                },
              },
            },
          },
        ),
      );
    });

    test('204 is returned with an empty body', () async {
      final res = await send('DELETE', '/items/1');
      expect(res.statusCode, 204);
      expect(await res.readAsString(), isEmpty);
    });

    test('204 is listed in routes', () async {
      final routes =
          (await jsonBody(await send('GET', '/__admin/routes')))['routes']
              as List;
      expect(routes.single['responses'], [204]);
    });
  });

  group('determinism', () {
    test('date-time and date fields are stable across requests', () async {
      await loadSpec(
        spec(
          paths: {
            '/events/{id}': {
              'get': {
                'responses': {
                  '200': jsonContent({
                    'type': 'object',
                    'properties': {
                      'at': {'type': 'string', 'format': 'date-time'},
                      'day': {'type': 'string', 'format': 'date'},
                    },
                  }),
                },
              },
            },
          },
        ),
      );

      final first = await jsonBody(await send('GET', '/events/1')) as Map;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final second = await jsonBody(await send('GET', '/events/1')) as Map;
      expect(second, first);
      expect(DateTime.parse(first['at'] as String).isUtc, isTrue);
      expect(first['day'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    });
  });

  group('invalid admin input returns 400', () {
    test('malformed JSON body', () async {
      final res = await send('PUT', '/__admin/rules/global', body: '{not json');
      expect(res.statusCode, 400);
    });

    test('wrong field type in global rules', () async {
      final res = await send(
        'PUT',
        '/__admin/rules/global',
        body: {'fixedDelayMs': 'abc'},
      );
      expect(res.statusCode, 400);
      expect((await jsonBody(res))['error'], contains('fixedDelayMs'));
    });

    test('out-of-range failureRate in route rules', () async {
      final res = await send(
        'PUT',
        '/__admin/rules/route/${Uri.encodeComponent('GET /x')}',
        body: {'failureRate': 2},
      );
      expect(res.statusCode, 400);
    });

    test('integral double is accepted as int', () async {
      final res = await send(
        'PUT',
        '/__admin/rules/global',
        body: {'forceStatus': 200.0},
      );
      expect(res.statusCode, 200);
    });

    test('invalid raw spec', () async {
      final res = await send(
        'POST',
        '/__admin/spec',
        body: {'source': 'raw', 'value': 'openapi: [unclosed'},
      );
      expect(res.statusCode, 400);
    });

    test('config with wrong rule types', () async {
      final res = await send(
        'POST',
        '/__admin/config',
        body: {
          'source': 'raw',
          'value': jsonEncode({
            'globalRules': {'forceStatus': 'teapot'},
          }),
        },
      );
      expect(res.statusCode, 400);
    });
  });

  test('every page linked from the docs index serves Swagger UI', () async {
    final index = await (await send('GET', '/__admin/docs')).readAsString();
    final links = RegExp(
      'href="([^"]+)"',
    ).allMatches(index).map((match) => match.group(1)!).toList();
    expect(links, hasLength(3));
    for (final link in links) {
      final res = await send('GET', link);
      expect(res.statusCode, 200, reason: link);
      expect(await res.readAsString(), contains('SwaggerUIBundle'));
    }
  });

  group('string patterns', () {
    Future<List<String>> samples(Map<String, dynamic> schema) async {
      await loadSpec(
        spec(
          paths: {
            '/s/{n}': {
              'get': {
                'responses': {
                  '200': jsonContent({
                    'type': 'object',
                    'properties': {'v': schema},
                  }),
                },
              },
            },
          },
        ),
      );
      return [
        for (var n = 0; n < 40; n++)
          (await jsonBody(await send('GET', '/s/$n')) as Map)['v'] as String,
      ];
    }

    for (final pattern in [
      r'^[a-z]+$',
      r'^ab?c*$',
      r'^\d{3}-\d{2,4}$',
      r'^[A-Z]{2,}$',
      r'^v\d+\.\d+$',
      r'^[\w.-]+@[a-z]+\.com$',
      r'^[^a-z]+$',
      r'^\$\d+$',
      r'^[a-z\]]+?$',
    ]) {
      test('values match $pattern', () async {
        final values = await samples({'type': 'string', 'pattern': pattern});
        expect(values, everyElement(matches(RegExp(pattern))));
        expect(values.toSet().length, greaterThan(1));
      });
    }

    test('unsupported syntax falls back to the example', () async {
      final values = await samples({
        'type': 'string',
        'pattern': r'^(foo|bar)$',
        'example': 'foo.bar',
      });
      expect(values, everyElement('foo.bar'));
    });
  });

  test('arrays respect minItems and maxItems', () async {
    Map<String, dynamic> array([int? min, int? max]) => {
      'type': 'array',
      'minItems': ?min,
      'maxItems': ?max,
      'items': {'type': 'integer'},
    };
    await loadSpec(
      spec(
        paths: {
          '/a/{n}': {
            'get': {
              'responses': {
                '200': jsonContent({
                  'type': 'object',
                  'properties': {
                    'none': array(),
                    'atLeast': array(6),
                    'atMost': array(null, 1),
                    'empty': array(null, 0),
                    'range': array(4, 5),
                    'wide': array(null, 1000),
                  },
                }),
              },
            },
          },
        },
      ),
    );
    for (var n = 0; n < 30; n++) {
      final body = await jsonBody(await send('GET', '/a/$n')) as Map;
      int length(String key) => (body[key] as List).length;
      expect(length('none'), inInclusiveRange(1, 3));
      expect(length('atLeast'), 6);
      expect(length('atMost'), 1);
      expect(length('empty'), 0);
      expect(length('range'), inInclusiveRange(4, 5));
      expect(length('wide'), inInclusiveRange(1, 3));
    }
  });

  group('admin API access', () {
    Future<int> status(
      String url, {
      String? origin,
      bool loopbackOnly = true,
    }) async {
      final controller = MockServerController(
        specRepository: OpenApiSpecRepository(),
        rules: RuleRepositoryInMemory(),
        generator: DataGenerator(),
        logger: Logger(),
      );
      final router = buildRouter(controller, loopbackOnly: loopbackOnly);
      final res = await router.call(
        Request('GET', Uri.parse(url), headers: {'origin': ?origin}),
      );
      return res.statusCode;
    }

    const local = 'http://localhost:8080/__admin/state';

    test('local clients are allowed', () async {
      expect(await status(local), 200);
      expect(await status('http://127.0.0.1:8080/__admin/state'), 200);
      expect(await status('http://[::1]:8080/__admin/state'), 200);
      expect(await status(local, origin: 'http://localhost:3000'), 200);
    });

    test('foreign origins are rejected', () async {
      for (final origin in [
        'https://evil.example',
        'http://localhost.evil.example',
        'null',
      ]) {
        expect(await status(local, origin: origin), 403, reason: origin);
        expect(
          await status(local, origin: origin, loopbackOnly: false),
          403,
          reason: origin,
        );
      }
    });

    test('foreign host names are rejected on loopback only', () async {
      const url = 'http://mock.example:8080/__admin/state';
      const origin = 'http://mock.example:8080';
      expect(await status(url), 403);
      expect(await status(url, origin: origin), 403);
      expect(await status(url, loopbackOnly: false), 200);
      expect(await status(url, origin: origin, loopbackOnly: false), 200);
    });
  });
}
