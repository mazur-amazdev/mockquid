import 'dart:convert';

Map<int, double>? readStatusWeights(dynamic raw) {
  if (raw is! Map) {
    return null;
  }
  final result = <int, double>{};
  raw.forEach((key, value) {
    final parsedKey = int.tryParse(key.toString());
    if (parsedKey == null) return;
    if (value is num) {
      result[parsedKey] = value.toDouble();
    }
  });
  return result;
}

class OpenApiSpec {
  OpenApiSpec({
    required this.title,
    required this.version,
    required this.routes,
    required this.models,
  });

  final String title;
  final String version;
  final List<RouteSpec> routes;
  final Map<String, SchemaSpec> models;
}

class RouteKey {
  const RouteKey(this.id);
  final String id;
}

class RouteSpec {
  RouteSpec({
    required this.key,
    required this.method,
    required this.pathTemplate,
    required this.pathParams,
    required this.queryParams,
    required this.requestBody,
    required this.responses,
  });

  final RouteKey key;
  final String method;
  final String pathTemplate;
  final Map<String, SchemaSpec> pathParams;
  final Map<String, SchemaSpec> queryParams;
  final SchemaSpec? requestBody;

  /// Declared responses by status code. A `null` schema means the response
  /// has no body (e.g. `204 No Content`).
  final Map<int, SchemaSpec?> responses;

  Map<String, dynamic> toJson() {
    final responseSchemas = <String, dynamic>{};
    for (final entry in responses.entries) {
      final schema = entry.value;
      if (schema != null) {
        responseSchemas[entry.key.toString()] = schema.toJson();
      }
    }
    return {
      'key': key.id,
      'method': method,
      'pathTemplate': pathTemplate,
      'pathParams': pathParams.keys.toList(),
      'queryParams': queryParams.keys.toList(),
      'responses': responses.keys.toList(),
      'responseSchemas': responseSchemas,
    };
  }
}

class SchemaSpec {
  const SchemaSpec({
    required this.type,
    this.name,
    this.format,
    this.enumValues,
    this.nullable,
    this.pattern,
    this.example,
    this.examples,
    this.minLength,
    this.maxLength,
    this.minimum,
    this.maximum,
    this.minItems,
    this.maxItems,
    this.requiredKeys,
    this.properties,
    this.items,
    this.oneOf,
    this.anyOf,
    this.allOf,
  });

  final String type;
  final String? name;
  final String? format;
  final List<dynamic>? enumValues;
  final bool? nullable;
  final String? pattern;
  final dynamic example;
  final List<dynamic>? examples;
  final int? minLength;
  final int? maxLength;
  final num? minimum;
  final num? maximum;
  final int? minItems;
  final int? maxItems;
  final List<String>? requiredKeys;
  final Map<String, SchemaSpec>? properties;
  final SchemaSpec? items;
  final List<SchemaSpec>? oneOf;
  final List<SchemaSpec>? anyOf;
  final List<SchemaSpec>? allOf;

  /// Returns a copy of this schema with [name] set, keeping every other field.
  SchemaSpec withName(String? name) {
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

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      if (name != null) 'name': name,
      if (format != null) 'format': format,
      if (enumValues != null) 'enum': enumValues,
      if (nullable != null) 'nullable': nullable,
      if (pattern != null) 'pattern': pattern,
      if (example != null) 'example': example,
      if (examples != null) 'examples': examples,
      if (minLength != null) 'minLength': minLength,
      if (maxLength != null) 'maxLength': maxLength,
      if (minimum != null) 'minimum': minimum,
      if (maximum != null) 'maximum': maximum,
      if (minItems != null) 'minItems': minItems,
      if (maxItems != null) 'maxItems': maxItems,
      if (requiredKeys != null) 'required': requiredKeys,
      if (properties != null)
        'properties': properties!.map(
          (key, value) => MapEntry(key, value.toJson()),
        ),
      if (items != null) 'items': items!.toJson(),
      if (oneOf != null)
        'oneOf': oneOf!.map((schema) => schema.toJson()).toList(),
      if (anyOf != null)
        'anyOf': anyOf!.map((schema) => schema.toJson()).toList(),
      if (allOf != null)
        'allOf': allOf!.map((schema) => schema.toJson()).toList(),
    };
  }
}

class MockRuleSet {
  const MockRuleSet({
    this.fixedDelay,
    this.failureRate,
    this.forceStatus,
    this.statusWeights,
    this.fixedBody,
    this.seedOverride,
  });

  final Duration? fixedDelay;
  final double? failureRate;
  final int? forceStatus;
  final Map<int, double>? statusWeights;
  final Map<String, dynamic>? fixedBody;
  final int? seedOverride;

  static MockRuleSet merge(
    MockRuleSet? global,
    MockRuleSet? route, {
    required String routeKey,
  }) {
    if (global == null && route == null) {
      return const MockRuleSet();
    }
    final base = global ?? const MockRuleSet();
    final override = route ?? const MockRuleSet();

    return MockRuleSet(
      fixedDelay: override.fixedDelay ?? base.fixedDelay,
      failureRate: override.failureRate ?? base.failureRate,
      forceStatus: override.forceStatus ?? base.forceStatus,
      statusWeights: override.statusWeights ?? base.statusWeights,
      fixedBody: override.fixedBody ?? base.fixedBody,
      seedOverride: override.seedOverride ?? base.seedOverride,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'fixedDelayMs': fixedDelay?.inMilliseconds,
      'failureRate': failureRate,
      'forceStatus': forceStatus,
      'statusWeights': statusWeights,
      'fixedBody': fixedBody,
      'seedOverride': seedOverride,
    };
  }

  /// Parses a rule set. Throws [FormatException] when a field has the wrong
  /// type, so callers can answer with `400 Bad Request`.
  static MockRuleSet fromJson(Map<String, dynamic> json) {
    final delayMs = _readInt(json, 'fixedDelayMs');
    final failureRate = _readNum(json, 'failureRate')?.toDouble();
    if (failureRate != null && (failureRate < 0 || failureRate > 1)) {
      throw const FormatException('failureRate must be between 0 and 1.');
    }
    final rawWeights = json['statusWeights'];
    if (rawWeights != null && rawWeights is! Map) {
      throw const FormatException('statusWeights must be an object.');
    }
    final rawBody = json['fixedBody'];
    if (rawBody != null && rawBody is! Map<String, dynamic>) {
      throw const FormatException('fixedBody must be an object.');
    }
    return MockRuleSet(
      fixedDelay: delayMs == null ? null : Duration(milliseconds: delayMs),
      failureRate: failureRate,
      forceStatus: _readInt(json, 'forceStatus'),
      statusWeights: readStatusWeights(rawWeights),
      fixedBody: rawBody as Map<String, dynamic>?,
      seedOverride: _readInt(json, 'seedOverride'),
    );
  }

  static num? _readNum(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is! num) {
      throw FormatException('$key must be a number.');
    }
    return value;
  }

  static int? _readInt(Map<String, dynamic> json, String key) {
    final value = _readNum(json, key);
    if (value == null) return null;
    if (value is int) return value;
    if (value == value.truncateToDouble()) return value.toInt();
    throw FormatException('$key must be an integer.');
  }
}

class MockResponse {
  MockResponse({
    required this.status,
    required this.headers,
    required this.body,
  });

  final int status;
  final Map<String, String> headers;
  final dynamic body;
}

String encodeJson(Object? value) => jsonEncode(value);
