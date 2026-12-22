import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

import '../domain/models.dart';

class OpenApiSpecRepository {
  Future<OpenApiSpec> load({
    required String source,
    required String value,
    Map<String, String>? headers,
  }) async {
    switch (source) {
      case 'url':
        return _fromUrl(value, headers);
      case 'file':
        return _fromFile(value);
      case 'raw':
        return _fromRaw(value);
      default:
        throw ArgumentError('Unknown source: $source');
    }
  }

  Future<OpenApiSpec> _fromUrl(String url, Map<String, String>? headers) async {
    final uri = Uri.parse(url);
    final client = HttpClient();
    final request = await client.getUrl(uri);
    headers?.forEach((key, value) {
      request.headers.set(key, value);
    });
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    client.close();
    return _parse(body);
  }

  Future<OpenApiSpec> _fromFile(String path) async {
    final body = await File(path).readAsString();
    return _parse(body);
  }

  Future<OpenApiSpec> _fromRaw(String raw) async {
    return _parse(raw);
  }

  OpenApiSpec _parse(String raw) {
    final doc = _parseYamlOrJson(raw);
    if (doc is! Map) {
      throw FormatException('Invalid OpenAPI document.');
    }
    final components = _extractComponents(doc);
    final models = _parseComponentSchemas(components);
    final info = doc['info'] as Map? ?? {};
    final title = (info['title'] ?? 'Mockquid').toString();
    final version = (info['version'] ?? '0.0.0').toString();
    final routes = _parseRoutes(doc, components);
    return OpenApiSpec(
      title: title,
      version: version,
      routes: routes,
      models: models,
    );
  }

  Map<String, dynamic> _extractComponents(Map doc) {
    final components = doc['components'];
    if (components is! Map) {
      return {};
    }
    final schemas = components['schemas'];
    if (schemas is! Map) {
      return {};
    }
    return schemas.cast<String, dynamic>();
  }

  Map<String, SchemaSpec> _parseComponentSchemas(
    Map<String, dynamic> components,
  ) {
    if (components.isEmpty) {
      return {};
    }
    final parsed = <String, SchemaSpec>{};
    components.forEach((name, schema) {
      if (schema is Map) {
        final spec = _parseSchema(schema, components, {name});
        if (spec != null) {
          parsed[name] = spec.withName(spec.name ?? name);
        }
      }
    });
    return parsed;
  }

  List<RouteSpec> _parseRoutes(Map doc, Map<String, dynamic> components) {
    final paths = doc['paths'];
    if (paths is! Map) {
      return [];
    }
    final routes = <RouteSpec>[];
    paths.forEach((pathTemplate, operations) {
      if (operations is! Map) return;
      operations.forEach((method, data) {
        if (data is! Map) return;
        final operationId = data['operationId']?.toString();
        final key = RouteKey(
          operationId ?? '${method.toString().toUpperCase()} $pathTemplate',
        );
        final requestBody = _parseRequestBody(data['requestBody'], components);
        final params = _parseParameters(data['parameters'], components);
        final responses = _parseResponses(data['responses'], components);
        routes.add(
          RouteSpec(
            key: key,
            method: method.toString().toUpperCase(),
            pathTemplate: pathTemplate.toString(),
            pathParams: params.pathParams,
            queryParams: params.queryParams,
            requestBody: requestBody,
            responses: responses,
          ),
        );
      });
    });
    return routes;
  }

  SchemaSpec? _parseRequestBody(
    dynamic requestBody,
    Map<String, dynamic> components,
  ) {
    if (requestBody is! Map) {
      return null;
    }
    final content = requestBody['content'];
    if (content is! Map || content.isEmpty) {
      return null;
    }
    final json =
        content['application/json'] as Map? ?? content.values.first as Map?;
    if (json == null) {
      return null;
    }
    return _parseSchema(json['schema'], components, {});
  }

  _ParsedParams _parseParameters(
    dynamic params,
    Map<String, dynamic> components,
  ) {
    final pathParams = <String, SchemaSpec>{};
    final queryParams = <String, SchemaSpec>{};
    if (params is! List) {
      return _ParsedParams(pathParams, queryParams);
    }
    for (final entry in params) {
      if (entry is! Map) continue;
      final name = entry['name']?.toString();
      final location = entry['in']?.toString();
      if (name == null || location == null) continue;
      final schema = _parseSchema(entry['schema'], components, {});
      if (schema == null) continue;
      if (location == 'path') {
        pathParams[name] = schema;
      }
      if (location == 'query') {
        queryParams[name] = schema;
      }
    }
    return _ParsedParams(pathParams, queryParams);
  }

  Map<int, SchemaSpec?> _parseResponses(
    dynamic responses,
    Map<String, dynamic> components,
  ) {
    final parsed = <int, SchemaSpec?>{};
    if (responses is! Map) {
      return parsed;
    }
    responses.forEach((statusCode, response) {
      final code = int.tryParse(statusCode.toString());
      if (code == null) return;
      if (response is! Map) return;
      final content = response['content'];
      if (content is! Map || content.isEmpty) {
        // Declared response without a body, e.g. `204 No Content`.
        parsed[code] = null;
        return;
      }
      final json =
          content['application/json'] as Map? ?? content.values.first as Map?;
      parsed[code] = json == null
          ? null
          : _parseSchema(json['schema'], components, {});
    });
    return parsed;
  }

  SchemaSpec? _parseSchema(
    dynamic raw,
    Map<String, dynamic> components,
    Set<String> refStack,
  ) {
    if (raw == null) {
      return null;
    }
    if (raw is! Map) {
      return null;
    }
    final ref = raw[r'$ref']?.toString();
    if (ref != null && ref.isNotEmpty) {
      final refName = _refToName(ref);
      if (refName == null) {
        return null;
      }
      if (refStack.contains(refName)) {
        return SchemaSpec(type: 'object', name: refName);
      }
      final referenced = components[refName];
      if (referenced is Map) {
        final nextStack = {...refStack, refName};
        final resolved = _parseSchema(referenced, components, nextStack);
        if (resolved == null) {
          return SchemaSpec(type: 'object', name: refName);
        }
        return resolved.withName(resolved.name ?? refName);
      }
    }
    final type = raw['type']?.toString() ?? 'object';
    final name = raw['title']?.toString();
    final format = raw['format']?.toString();
    final enumValues = raw['enum'] is List
        ? List<dynamic>.from(raw['enum'])
        : null;
    final nullable = raw['nullable'] as bool?;
    final pattern = raw['pattern']?.toString();
    final example = raw['example'];
    final examples = raw['examples'] is List
        ? List<dynamic>.from(raw['examples'])
        : null;
    final minLength = raw['minLength'] as int?;
    final maxLength = raw['maxLength'] as int?;
    final minimum = raw['minimum'] as num?;
    final maximum = raw['maximum'] as num?;
    final minItems = raw['minItems'] as int?;
    final maxItems = raw['maxItems'] as int?;
    final requiredKeys = raw['required'] is List
        ? (raw['required'] as List).map((e) => e.toString()).toList()
        : null;
    final oneOf = _parseSchemaList(raw['oneOf'], components, refStack);
    final anyOf = _parseSchemaList(raw['anyOf'], components, refStack);
    final allOf = _parseSchemaList(raw['allOf'], components, refStack);
    Map<String, SchemaSpec>? properties;
    if (raw['properties'] is Map) {
      properties = {};
      (raw['properties'] as Map).forEach((key, value) {
        final parsed = _parseSchema(value, components, refStack);
        if (parsed != null) {
          properties![key.toString()] = parsed;
        }
      });
    }
    final items = raw['items'] is Map
        ? _parseSchema(raw['items'], components, refStack)
        : null;
    return SchemaSpec(
      type: type,
      name: name,
      format: format,
      enumValues: enumValues,
      nullable: nullable,
      pattern: pattern,
      example: example,
      examples: examples,
      minLength: minLength,
      maxLength: maxLength,
      minimum: minimum,
      maximum: maximum,
      minItems: minItems,
      maxItems: maxItems,
      requiredKeys: requiredKeys,
      properties: properties,
      items: items,
      oneOf: oneOf,
      anyOf: anyOf,
      allOf: allOf,
    );
  }

  List<SchemaSpec>? _parseSchemaList(
    dynamic raw,
    Map<String, dynamic> components,
    Set<String> refStack,
  ) {
    if (raw is! List) {
      return null;
    }
    final result = <SchemaSpec>[];
    for (final entry in raw) {
      final parsed = _parseSchema(entry, components, refStack);
      if (parsed != null) {
        result.add(parsed);
      }
    }
    return result.isEmpty ? null : result;
  }

  String? _refToName(String ref) {
    if (!ref.startsWith('#/components/schemas/')) {
      return null;
    }
    return ref.substring('#/components/schemas/'.length);
  }

  dynamic _parseYamlOrJson(String raw) {
    try {
      return jsonDecode(raw);
    } catch (_) {
      return loadYaml(raw);
    }
  }
}

class _ParsedParams {
  _ParsedParams(this.pathParams, this.queryParams);
  final Map<String, SchemaSpec> pathParams;
  final Map<String, SchemaSpec> queryParams;
}
