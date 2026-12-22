import 'dart:async';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:json2yaml/json2yaml.dart';

import '../domain/models.dart';
import '../domain/route_table.dart';
import '../infrastructure/config_repository.dart';
import '../infrastructure/data_generator.dart';
import '../infrastructure/logger.dart';
import '../infrastructure/openapi_repository.dart';
import '../infrastructure/rules_repository.dart';
import '../transport/http.dart';
import '../transport/router.dart';
import 'use_cases.dart';

class MockServerController {
  MockServerController({
    required this.specRepository,
    required this.rules,
    required this.generator,
    required this.logger,
    MockConfigRepository? configRepository,
  }) : configRepository = configRepository ?? MockConfigRepository();

  final OpenApiSpecRepository specRepository;
  final MockConfigRepository configRepository;
  final RuleRepository rules;
  final DataGenerator generator;
  final Logger logger;

  final MockServerSession _session = MockServerSession();

  Future<Response> handleRequest(Request request) async {
    if (!_session.running) {
      return Response(503, body: encodeJson({'error': 'server_stopped'}));
    }
    final match = _session.routeTable.match(request.method, request.url.path);
    if (match == null) {
      return Response.notFound(encodeJson({'error': 'route_not_found'}));
    }

    final routeRules = rules.getRoute(match.route.key.id);
    final effectiveRules = MockRuleSet.merge(
      rules.getGlobal(),
      routeRules,
      routeKey: match.route.key.id,
    );

    if (effectiveRules.fixedDelay != null) {
      await Future<void>.delayed(effectiveRules.fixedDelay!);
    }

    final ctx = await RequestContext.fromRequest(request, match);
    final overrides = _session.modelOverrides;
    final mockResponse = generator.generate(
      match.route,
      effectiveRules,
      ctx,
      overrides,
    );

    return Response(
      mockResponse.status,
      body: mockResponse.body == null ? null : encodeJson(mockResponse.body),
      headers: mockResponse.headers,
    );
  }

  Future<Response> loadSpecHandler(Request request) async {
    final payload = await readJson(request);
    final source = payload['source'];
    final value = payload['value'];
    final headers = _readHeaders(payload['headers']);
    if (source is! String || value is! String) {
      return badRequest('Invalid payload. Expected {source, value}.');
    }

    try {
      final spec = await specRepository.load(
        source: source,
        value: value,
        headers: headers,
      );
      _session.spec = spec;
      _session.routeTable = BuildRouteTableUseCase().execute(spec);
      _session.loadedAt = DateTime.now().toUtc();
      return Response.ok(encodeJson({'status': 'ok'}));
    } on FormatException catch (error) {
      logger.error('Invalid spec: $error');
      return badRequest('Invalid spec: ${error.message}');
    } catch (error) {
      logger.error('Failed to load spec: $error');
      return serverError('Failed to load spec.');
    }
  }

  Future<Response> loadConfigHandler(Request request) async {
    final payload = await readJson(request);
    final source = payload['source'];
    final value = payload['value'];
    final headers = _readHeaders(payload['headers']);
    if (source is! String || value is! String) {
      return badRequest('Invalid payload. Expected {source, value}.');
    }

    try {
      final config = await configRepository.load(
        source: source,
        value: value,
        headers: headers,
      );
      if (config.globalRules != null) {
        rules.setGlobal(config.globalRules!);
      }
      config.routeRules.forEach(rules.setRoute);
      config.modelOverrides.forEach((name, override) {
        rules.setModelOverride(name, override);
        _session.modelOverrides[name] = override;
      });
      return Response.ok(encodeJson({'status': 'ok'}));
    } on FormatException catch (error) {
      logger.error('Invalid config: $error');
      return badRequest('Invalid config: ${error.message}');
    } catch (error) {
      logger.error('Failed to load config: $error');
      return serverError('Failed to load config.');
    }
  }

  Map<String, String>? _readHeaders(dynamic raw) {
    if (raw is! Map) {
      return null;
    }
    final result = <String, String>{};
    raw.forEach((key, value) {
      result[key.toString()] = value.toString();
    });
    return result;
  }

  Future<Response> startHandler(Request request) async {
    _session.running = true;
    return Response.ok(encodeJson({'status': 'running'}));
  }

  Future<Response> stopHandler(Request request) async {
    _session.running = false;
    return Response.ok(encodeJson({'status': 'stopped'}));
  }

  Future<Response> reloadHandler(Request request) async {
    if (_session.spec == null) {
      return badRequest('No spec loaded.');
    }
    _session.routeTable = BuildRouteTableUseCase().execute(_session.spec!);
    return Response.ok(encodeJson({'status': 'reloaded'}));
  }

  Future<Response> routesHandler(Request request) async {
    final routes = _session.routeTable.routes
        .map((route) => route.toJson())
        .toList();
    return Response.ok(encodeJson({'routes': routes}));
  }

  Future<Response> setGlobalRulesHandler(Request request) async {
    final payload = await readJson(request);
    rules.setGlobal(MockRuleSet.fromJson(payload));
    return Response.ok(encodeJson({'status': 'ok'}));
  }

  Future<Response> setRouteRulesHandler(Request request) async {
    final payload = await readJson(request);
    final rawRouteKey = request.params['routeKey'];
    if (rawRouteKey == null || rawRouteKey.isEmpty) {
      return badRequest('Missing route key.');
    }
    final routeKey = Uri.decodeComponent(rawRouteKey);
    rules.setRoute(routeKey, MockRuleSet.fromJson(payload));
    return Response.ok(encodeJson({'status': 'ok'}));
  }

  Future<Response> stateHandler(Request request) async {
    final specInfo = _session.spec == null
        ? null
        : {
            'title': _session.spec!.title,
            'version': _session.spec!.version,
            'routeCount': _session.routeTable.routes.length,
          };

    return Response.ok(
      encodeJson({
        'running': _session.running,
        'loadedAt': _session.loadedAt?.toIso8601String(),
        'spec': specInfo,
      }),
    );
  }

  Future<Response> modelsHandler(Request request) async {
    if (_session.spec == null) {
      return Response.ok(encodeJson({'models': []}));
    }
    final models = _session.spec!.models.entries.map((entry) {
      final override =
          rules.getModelOverride(entry.key) ?? const <String, dynamic>{};
      return {
        'name': entry.key,
        'schema': entry.value.toJson(),
        'override': override,
      };
    }).toList();
    return Response.ok(encodeJson({'models': models}));
  }

  Future<Response> setModelOverrideHandler(Request request) async {
    final modelName = request.params['modelName'];
    if (modelName == null || modelName.isEmpty) {
      return badRequest('Missing model name.');
    }
    final payload = await readJson(request);
    rules.setModelOverride(modelName, payload);
    _session.modelOverrides[modelName] = payload;
    return Response.ok(encodeJson({'status': 'ok'}));
  }

  Future<Response> openApiHandler(Request request) async {
    return _openApiJsonResponse(
      _buildOpenApiSpec(includeAdmin: true, includeLoaded: true),
    );
  }

  Future<Response> openApiAdminHandler(Request request) async {
    return _openApiJsonResponse(
      _buildOpenApiSpec(includeAdmin: true, includeLoaded: false),
    );
  }

  Future<Response> openApiSpecHandler(Request request) async {
    return _openApiJsonResponse(
      _buildOpenApiSpec(includeAdmin: false, includeLoaded: true),
    );
  }

  Future<Response> openApiYamlHandler(Request request) async {
    return _openApiYamlResponse(
      _buildOpenApiSpec(includeAdmin: true, includeLoaded: true),
    );
  }

  Future<Response> openApiAdminYamlHandler(Request request) async {
    return _openApiYamlResponse(
      _buildOpenApiSpec(includeAdmin: true, includeLoaded: false),
    );
  }

  Future<Response> openApiSpecYamlHandler(Request request) async {
    return _openApiYamlResponse(
      _buildOpenApiSpec(includeAdmin: false, includeLoaded: true),
    );
  }

  Future<Response> docsHandler(Request request) async {
    return Response.ok(
      _docsIndexHtml(),
      headers: const {'content-type': 'text/html; charset=utf-8'},
    );
  }

  Future<Response> docsCombinedHandler(Request request) async {
    return Response.ok(
      _swaggerHtml('Mockquid API', '$adminPrefix/openapi.json'),
      headers: const {'content-type': 'text/html; charset=utf-8'},
    );
  }

  Future<Response> docsAdminHandler(Request request) async {
    return Response.ok(
      _swaggerHtml('Mockquid Admin API', '$adminPrefix/openapi.admin.json'),
      headers: const {'content-type': 'text/html; charset=utf-8'},
    );
  }

  Future<Response> docsSpecHandler(Request request) async {
    return Response.ok(
      _swaggerHtml('Mockquid Loaded Spec', '$adminPrefix/openapi.spec.json'),
      headers: const {'content-type': 'text/html; charset=utf-8'},
    );
  }

  Map<String, dynamic> _buildOpenApiSpec({
    required bool includeAdmin,
    required bool includeLoaded,
  }) {
    final paths = <String, dynamic>{};
    if (includeAdmin) {
      paths.addAll(_adminOpenApiPaths());
    }
    final loaded = _session.spec;
    if (includeLoaded && loaded != null) {
      for (final route in loaded.routes) {
        final path = route.pathTemplate.startsWith('/')
            ? route.pathTemplate
            : '/${route.pathTemplate}';
        final method = route.method.toLowerCase();
        final op = _buildRouteOperation(route, loaded.models);
        final existing = paths[path] as Map<String, dynamic>? ?? {};
        existing[method] = op;
        paths[path] = existing;
      }
    }

    final components = <String, dynamic>{};
    if (includeLoaded && loaded != null && loaded.models.isNotEmpty) {
      components['schemas'] = loaded.models.map(
        (key, value) => MapEntry(key, value.toJson()),
      );
    }

    return {
      'openapi': '3.0.3',
      'info': {
        'title': includeAdmin && includeLoaded
            ? 'Mockquid Embedded Server'
            : includeAdmin
            ? 'Mockquid Admin API'
            : 'Mockquid Loaded Spec',
        'version': '1.0.0',
      },
      'servers': [
        {'url': '/'},
      ],
      'paths': paths,
      if (components.isNotEmpty) 'components': components,
    };
  }

  Map<String, dynamic> _adminOpenApiPaths() {
    return {
      '/__admin/spec': {
        'post': {
          'tags': ['admin'],
          'summary': 'Load OpenAPI spec',
          'requestBody': {
            'required': true,
            'content': {
              'application/json': {
                'schema': {
                  'type': 'object',
                  'properties': {
                    'source': {'type': 'string'},
                    'value': {'type': 'string'},
                    'headers': {
                      'type': 'object',
                      'additionalProperties': {'type': 'string'},
                    },
                  },
                  'required': ['source', 'value'],
                },
              },
            },
          },
          'responses': {
            '200': {
              'description': 'OK',
              'content': {
                'application/json': {
                  'schema': {'type': 'object'},
                },
              },
            },
          },
        },
      },
      '/__admin/server/start': _simpleAdminPost('Start server'),
      '/__admin/server/stop': _simpleAdminPost('Stop server'),
      '/__admin/server/reload': _simpleAdminPost('Reload routes'),
      '/__admin/routes': _simpleAdminGet('List routes'),
      '/__admin/models': _simpleAdminGet('List models'),
      '/__admin/models/{modelName}/override': {
        'put': {
          'tags': ['admin'],
          'summary': 'Set model override',
          'parameters': [
            {
              'name': 'modelName',
              'in': 'path',
              'required': true,
              'schema': {'type': 'string'},
            },
          ],
          'requestBody': {
            'required': true,
            'content': {
              'application/json': {
                'schema': {'type': 'object'},
              },
            },
          },
          'responses': {
            '200': {'description': 'OK'},
          },
        },
      },
      '/__admin/rules/global': {
        'put': {
          'tags': ['admin'],
          'summary': 'Set global rules',
          'requestBody': {
            'required': true,
            'content': {
              'application/json': {
                'schema': {'type': 'object'},
              },
            },
          },
          'responses': {
            '200': {'description': 'OK'},
          },
        },
      },
      '/__admin/rules/route/{routeKey}': {
        'put': {
          'tags': ['admin'],
          'summary': 'Set route rules',
          'parameters': [
            {
              'name': 'routeKey',
              'in': 'path',
              'required': true,
              'schema': {'type': 'string'},
            },
          ],
          'requestBody': {
            'required': true,
            'content': {
              'application/json': {
                'schema': {'type': 'object'},
              },
            },
          },
          'responses': {
            '200': {'description': 'OK'},
          },
        },
      },
      '/__admin/state': _simpleAdminGet('Server state'),
      '/__admin/openapi.json': _simpleAdminGet('This OpenAPI document'),
    };
  }

  Map<String, dynamic> _simpleAdminGet(String summary) {
    return {
      'get': {
        'tags': ['admin'],
        'summary': summary,
        'responses': {
          '200': {'description': 'OK'},
        },
      },
    };
  }

  Map<String, dynamic> _simpleAdminPost(String summary) {
    return {
      'post': {
        'tags': ['admin'],
        'summary': summary,
        'responses': {
          '200': {'description': 'OK'},
        },
      },
    };
  }

  Map<String, dynamic> _buildRouteOperation(
    RouteSpec route,
    Map<String, SchemaSpec> models,
  ) {
    final parameters = <Map<String, dynamic>>[];
    for (final entry in route.pathParams.entries) {
      parameters.add({
        'name': entry.key,
        'in': 'path',
        'required': true,
        'schema': _schemaOrRef(entry.value, models),
      });
    }
    for (final entry in route.queryParams.entries) {
      parameters.add({
        'name': entry.key,
        'in': 'query',
        'required': false,
        'schema': _schemaOrRef(entry.value, models),
      });
    }

    final responses = <String, dynamic>{};
    for (final entry in route.responses.entries) {
      final schema = entry.value;
      responses[entry.key.toString()] = {
        'description': 'Response ${entry.key}',
        if (schema != null)
          'content': {
            'application/json': {'schema': _schemaOrRef(schema, models)},
          },
      };
    }

    return {
      'tags': ['spec'],
      if (parameters.isNotEmpty) 'parameters': parameters,
      if (route.requestBody != null)
        'requestBody': {
          'required': true,
          'content': {
            'application/json': {
              'schema': _schemaOrRef(route.requestBody!, models),
            },
          },
        },
      'responses': responses,
    };
  }

  Map<String, dynamic> _schemaOrRef(
    SchemaSpec schema,
    Map<String, SchemaSpec> models,
  ) {
    final name = schema.name;
    if (name != null && models.containsKey(name)) {
      return {'\$ref': '#/components/schemas/$name'};
    }
    return schema.toJson();
  }

  Response _openApiJsonResponse(Map<String, dynamic> spec) {
    return Response.ok(
      encodeJson(spec),
      headers: const {'content-type': 'application/json'},
    );
  }

  Response _openApiYamlResponse(Map<String, dynamic> spec) {
    final yaml = json2yaml(spec);
    return Response.ok(
      yaml,
      headers: const {'content-type': 'text/yaml; charset=utf-8'},
    );
  }

  String _docsIndexHtml() {
    return '''
<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8"/>
    <meta name="viewport" content="width=device-width, initial-scale=1"/>
    <title>Mockquid Docs</title>
    <style>
      body{font-family:system-ui,-apple-system,Segoe UI,Roboto,Arial,sans-serif;background:#0b0f1a;color:#e6e8f0;margin:0;padding:32px;}
      a{color:#22e6d8;text-decoration:none;}
      .card{background:#141826;border:1px solid rgba(255,255,255,.08);border-radius:16px;padding:20px;margin-bottom:16px;}
      .title{font-size:22px;margin:0 0 8px;}
      .muted{color:#a6b0cf;}
    </style>
  </head>
  <body>
    <div class="card">
      <div class="title">Mockquid Swagger</div>
      <div class="muted">Choose a spec to view:</div>
      <ul>
        <li><a href="$adminPrefix/docs/combined">Combined (Admin + Loaded)</a></li>
        <li><a href="$adminPrefix/docs/admin">Admin API</a></li>
        <li><a href="$adminPrefix/docs/spec">Loaded Spec</a></li>
      </ul>
    </div>
  </body>
</html>
''';
  }

  String _swaggerHtml(String title, String specUrl) {
    return '''
<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8"/>
    <meta name="viewport" content="width=device-width, initial-scale=1"/>
    <title>$title</title>
    <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5/swagger-ui.css"/>
    <style>
      body{margin:0;background:#0b0f1a;}
      #swagger-ui{margin:0;}
    </style>
  </head>
  <body>
    <div id="swagger-ui"></div>
    <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-bundle.js"></script>
    <script>
      window.ui = SwaggerUIBundle({
        url: '$specUrl',
        dom_id: '#swagger-ui',
        presets: [SwaggerUIBundle.presets.apis],
        layout: 'BaseLayout'
      });
    </script>
  </body>
</html>
''';
  }
}

class MockServerSession {
  OpenApiSpec? spec;
  RouteTable routeTable = RouteTable([]);
  bool running = true;
  DateTime? loadedAt;
  final Map<String, Map<String, dynamic>> modelOverrides = {};
}
