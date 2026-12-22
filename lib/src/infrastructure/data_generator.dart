import 'dart:math';

import '../domain/models.dart';
import '../transport/http.dart';

class DataGenerator {
  MockResponse generate(
    RouteSpec route,
    MockRuleSet rules,
    RequestContext ctx,
    Map<String, Map<String, dynamic>> modelOverrides,
  ) {
    if (rules.fixedBody != null) {
      return MockResponse(
        status: rules.forceStatus ?? _pickStatus(route, rules),
        headers: const {'content-type': 'application/json'},
        body: rules.fixedBody,
      );
    }

    final status = rules.forceStatus ?? _pickStatus(route, rules);
    final declared = route.responses.containsKey(status);
    // A declared status without a schema (e.g. 204) has no body. For an
    // undeclared status (forced via rules) fall back to any known schema.
    final schema = declared
        ? route.responses[status]
        : route.responses.values.whereType<SchemaSpec>().firstOrNull;
    if (schema == null) {
      return MockResponse(
        status: status,
        headers: const {},
        body: declared ? null : <String, dynamic>{},
      );
    }
    final seed = rules.seedOverride ?? _deriveSeed(route.key.id, ctx);
    final rng = Random(seed);
    final body = _generate(
      schema,
      rng,
      0,
      modelOverrides,
      rootModelName: schema.name,
    );

    return MockResponse(
      status: status,
      headers: const {'content-type': 'application/json'},
      body: body,
    );
  }

  int _pickStatus(RouteSpec route, MockRuleSet rules) {
    final weights = rules.statusWeights;
    if (weights != null && weights.isNotEmpty) {
      final total = weights.values.fold<double>(0, (sum, value) => sum + value);
      var roll = Random().nextDouble() * total;
      for (final entry in weights.entries) {
        roll -= entry.value;
        if (roll <= 0) {
          return entry.key;
        }
      }
    }
    if (rules.failureRate != null &&
        Random().nextDouble() < rules.failureRate!) {
      final failures = route.responses.keys
          .where((status) => status >= 400)
          .toList();
      if (failures.isNotEmpty) {
        return failures.first;
      }
    }
    if (route.responses.containsKey(200)) {
      return 200;
    }
    if (route.responses.containsKey(201)) {
      return 201;
    }
    if (route.responses.isNotEmpty) {
      return route.responses.keys.first;
    }
    return 200;
  }

  int _deriveSeed(String routeKey, RequestContext ctx) {
    final pathPart = ctx.pathParams.values.join(':');
    return routeKey.hashCode ^ pathPart.hashCode;
  }

  dynamic _generate(
    SchemaSpec schema,
    Random rng,
    int depth,
    Map<String, Map<String, dynamic>> modelOverrides, {
    required String? rootModelName,
  }) {
    if (depth > 6) {
      return null;
    }
    final overrideKey = schema.name ?? (depth == 0 ? rootModelName : null);
    final override = overrideKey == null ? null : modelOverrides[overrideKey];
    if (override != null) {
      if (schema.type == 'object') {
        final generated = _generateObject(
          schema,
          rng,
          depth,
          modelOverrides,
          rootModelName: rootModelName,
        );
        return _mergeOverrides(generated, override);
      }
      return override;
    }
    final variants = schema.oneOf ?? schema.anyOf;
    if (variants != null &&
        variants.isNotEmpty &&
        (schema.properties == null || schema.properties!.isEmpty)) {
      final variant = variants[rng.nextInt(variants.length)];
      return _generate(
        variant,
        rng,
        depth,
        modelOverrides,
        rootModelName: rootModelName,
      );
    }
    if (schema.enumValues != null && schema.enumValues!.isNotEmpty) {
      return schema.enumValues![rng.nextInt(schema.enumValues!.length)];
    }
    switch (schema.type) {
      case 'string':
        return _stringValue(schema, rng);
      case 'integer':
        return _intValue(schema, rng);
      case 'number':
        return _numValue(schema, rng);
      case 'boolean':
        return rng.nextBool();
      case 'array':
        final items = schema.items ?? const SchemaSpec(type: 'string');
        final length = _arrayLength(schema, rng);
        return List.generate(
          length,
          (_) => _generate(
            items,
            rng,
            depth + 1,
            modelOverrides,
            rootModelName: rootModelName,
          ),
        );
      case 'object':
      default:
        return _generateObject(
          schema,
          rng,
          depth,
          modelOverrides,
          rootModelName: rootModelName,
        );
    }
  }

  /// 1 to 3 items unless `minItems` / `maxItems` require something else.
  int _arrayLength(SchemaSpec schema, Random rng) {
    final limit = schema.maxItems;
    final lower = schema.minItems ?? (limit == null ? 1 : min(1, limit));
    final upper = max(lower, 3);
    return _bounded(rng, lower, limit == null ? upper : min(upper, limit));
  }

  Map<String, dynamic> _generateObject(
    SchemaSpec schema,
    Random rng,
    int depth,
    Map<String, Map<String, dynamic>> modelOverrides, {
    required String? rootModelName,
  }) {
    final props = schema.properties ?? const <String, SchemaSpec>{};
    final result = <String, dynamic>{};
    // allOf: merge the generated objects of every part, then own properties.
    // The parser already cuts circular $refs, so recursion here is finite.
    for (final part in schema.allOf ?? const <SchemaSpec>[]) {
      final value = _generate(
        part,
        rng,
        depth,
        modelOverrides,
        rootModelName: rootModelName,
      );
      if (value is Map<String, dynamic>) {
        result.addAll(value);
      }
    }
    for (final entry in props.entries) {
      result[entry.key] = _generate(
        entry.value,
        rng,
        depth + 1,
        modelOverrides,
        rootModelName: rootModelName,
      );
    }
    return result;
  }

  Map<String, dynamic> _mergeOverrides(
    Map<String, dynamic> base,
    Map<String, dynamic> overrides,
  ) {
    final result = Map<String, dynamic>.from(base);
    overrides.forEach((key, value) {
      final current = result[key];
      if (current is Map<String, dynamic> && value is Map<String, dynamic>) {
        result[key] = _mergeOverrides(current, value);
      } else {
        result[key] = value;
      }
    });
    return result;
  }

  String _stringValue(SchemaSpec schema, Random rng) {
    final pattern = schema.pattern;
    final example = _exampleString(schema);
    final derivedPattern =
        (pattern == null || pattern.isEmpty) && example != null
        ? _derivePatternFromExample(example)
        : pattern;
    if (derivedPattern != null && derivedPattern.isNotEmpty) {
      final value = _stringFromPattern(derivedPattern, rng);
      if (value != null) return value;
    }
    if (example != null && example.isNotEmpty) {
      return example;
    }
    switch (schema.format) {
      case 'uuid':
        return _uuid(rng);
      case 'date-time':
        return _dateTime(rng).toIso8601String();
      case 'date':
        return _dateTime(rng).toIso8601String().substring(0, 10);
      case 'email':
        return 'user${rng.nextInt(1000)}@example.com';
      case 'uri':
        return 'https://example.com/${rng.nextInt(1000)}';
    }
    final min = schema.minLength ?? 3;
    final max = schema.maxLength ?? 12;
    final length = _bounded(rng, min, max);
    final chars = List.generate(length, (_) => _alphaNum(rng));
    return chars.join();
  }

  String? _exampleString(SchemaSpec schema) {
    if (schema.example is String) {
      return schema.example as String;
    }
    if (schema.examples is List) {
      for (final value in schema.examples!) {
        if (value is String && value.isNotEmpty) {
          return value;
        }
      }
    }
    return null;
  }

  String? _derivePatternFromExample(String example) {
    // Examples with punctuation such as emails, URLs and versions only make
    // sense as a whole, so they are returned unchanged.
    if (example.isEmpty || example.contains(RegExp(r'[\\.^$|?*+()\[\]{}]'))) {
      return null;
    }
    final buffer = StringBuffer('^');
    var i = 0;
    while (i < example.length) {
      final ch = example[i];
      final cls = _charClassForExample(ch);
      var count = 1;
      while (i + count < example.length &&
          _charClassForExample(example[i + count]) == cls) {
        count++;
      }
      if (cls == 'literal') {
        for (var j = 0; j < count; j++) {
          buffer.write(example[i + j]);
        }
      } else {
        buffer.write(cls);
        if (count > 1) {
          buffer.write('{$count}');
        }
      }
      i += count;
    }
    buffer.write(r'$');
    return buffer.toString();
  }

  String _charClassForExample(String ch) {
    final code = ch.codeUnitAt(0);
    if (code >= 48 && code <= 57) return r'\d';
    if ((code >= 65 && code <= 90) || (code >= 97 && code <= 122)) {
      return r'[A-Za-z]';
    }
    if (ch == '_' || ch == '-') return ch;
    if (ch.trim().isEmpty) return r'\s';
    return 'literal';
  }

  static const _digits = '0123456789';
  static const _letters =
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';

  /// Upper bound of extra repetitions for `+`, `*` and `{n,}`.
  static const _openQuantifierExtra = 7;

  static final _quantifier = RegExp(r'(?:([+*?])|\{(\d+)(,(\d*))?\})\??');

  /// Generates a string matching [pattern], or returns `null` if the pattern
  /// uses syntax that is not supported (groups, alternation, inner anchors).
  String? _stringFromPattern(String pattern, Random rng) {
    var source = pattern.trim();
    if (source.startsWith('^')) source = source.substring(1);
    if (source.endsWith(r'$') && !source.endsWith(r'\$')) {
      source = source.substring(0, source.length - 1);
    }
    if (source.isEmpty) return null;
    final buf = StringBuffer();
    var i = 0;
    while (i < source.length) {
      final ch = source[i];
      final String? pool;
      if (ch == r'\') {
        if (i + 1 >= source.length) return null;
        pool = _charPoolForEscape(source[i + 1]);
        i += 2;
      } else if (ch == '[') {
        final end = _classEnd(source, i);
        if (end == -1) return null;
        pool = _charPoolForClass(source.substring(i + 1, end));
        i = end + 1;
      } else if (r'(){}|^$+*?'.contains(ch)) {
        return null;
      } else {
        pool = ch == '.' ? '$_letters$_digits' : ch;
        i += 1;
      }
      if (pool == null || pool.isEmpty) return null;

      var least = 1;
      var most = 1;
      final quantifier = _quantifier.matchAsPrefix(source, i);
      if (quantifier != null) {
        i = quantifier.end;
        final symbol = quantifier.group(1);
        if (symbol != null) {
          least = symbol == '+' ? 1 : 0;
          most = symbol == '?' ? 1 : least + _openQuantifierExtra;
        } else {
          least = int.parse(quantifier.group(2)!);
          final upper = quantifier.group(4);
          most = quantifier.group(3) == null
              ? least
              : upper!.isEmpty
              ? least + _openQuantifierExtra
              : int.parse(upper);
        }
      }
      final count = _bounded(rng, least, most);
      for (var j = 0; j < count; j++) {
        buf.write(pool.length == 1 ? pool : pool[rng.nextInt(pool.length)]);
      }
    }
    return buf.toString();
  }

  /// Index of the `]` closing the character class that starts at [start].
  int _classEnd(String source, int start) {
    for (var i = start + 1; i < source.length; i++) {
      if (source[i] == r'\') {
        i++;
      } else if (source[i] == ']') {
        return i;
      }
    }
    return -1;
  }

  /// Characters matched by `\[ch]`, or `null` if the escape is not supported.
  String? _charPoolForEscape(String ch) {
    switch (ch) {
      case 'd':
        return _digits;
      case 'w':
        return '$_letters${_digits}_';
      case 's':
        return ' ';
    }
    // Escaped punctuation is a literal; other letters and digits are special
    // sequences such as `\b`, `\D` or back references.
    return '$_letters$_digits'.contains(ch) ? null : ch;
  }

  String? _charPoolForClass(String raw) {
    final negated = raw.startsWith('^');
    final body = negated ? raw.substring(1) : raw;
    final chars = <int>{};
    var i = 0;
    while (i < body.length) {
      if (body[i] == r'\') {
        if (i + 1 >= body.length) return null;
        final escaped = _charPoolForEscape(body[i + 1]);
        if (escaped == null) return null;
        chars.addAll(escaped.codeUnits);
        i += 2;
      } else if (i + 2 < body.length &&
          body[i + 1] == '-' &&
          body[i + 2] != r'\') {
        final end = body.codeUnitAt(i + 2);
        for (var code = body.codeUnitAt(i); code <= end; code++) {
          chars.add(code);
        }
        i += 3;
      } else {
        chars.add(body.codeUnitAt(i));
        i += 1;
      }
    }
    if (!negated) return String.fromCharCodes(chars);
    return String.fromCharCodes(
      '$_letters$_digits-_ .'.codeUnits.where((code) => !chars.contains(code)),
    );
  }

  String _alphaNum(Random rng) {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return chars[rng.nextInt(chars.length)];
  }

  int _intValue(SchemaSpec schema, Random rng) {
    final min = schema.minimum?.toInt() ?? 0;
    final max = schema.maximum?.toInt() ?? min + 100;
    return min + rng.nextInt((max - min + 1).clamp(1, 100000));
  }

  num _numValue(SchemaSpec schema, Random rng) {
    final min = schema.minimum ?? 0;
    final max = schema.maximum ?? min + 100;
    return min + rng.nextDouble() * (max - min);
  }

  int _bounded(Random rng, int min, int max) {
    if (max <= min) return min;
    return min + rng.nextInt(max - min + 1);
  }

  /// Deterministic timestamp derived from [rng]: a whole second within the
  /// two years following 2024-01-01 UTC.
  DateTime _dateTime(Random rng) {
    const twoYearsInSeconds = 2 * 365 * 24 * 60 * 60;
    final offset = rng.nextInt(twoYearsInSeconds);
    return DateTime.utc(2024).add(Duration(seconds: offset));
  }

  String _uuid(Random rng) {
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).toList();
    return '${hex.sublist(0, 4).join()}-${hex.sublist(4, 6).join()}-${hex.sublist(6, 8).join()}-${hex.sublist(8, 10).join()}-${hex.sublist(10, 16).join()}';
  }
}

extension IterableFirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
