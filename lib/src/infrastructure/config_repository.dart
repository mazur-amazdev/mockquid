import 'dart:convert';
import 'dart:io';

import '../domain/models.dart';

class MockConfig {
  const MockConfig({
    this.globalRules,
    this.routeRules = const {},
    this.modelOverrides = const {},
  });

  final MockRuleSet? globalRules;
  final Map<String, MockRuleSet> routeRules;
  final Map<String, Map<String, dynamic>> modelOverrides;

  static MockConfig fromJson(Map<String, dynamic> json) {
    MockRuleSet? globalRules;
    final rawGlobal = json['globalRules'];
    if (rawGlobal is Map<String, dynamic>) {
      globalRules = MockRuleSet.fromJson(rawGlobal);
    }

    final routeRules = <String, MockRuleSet>{};
    final rawRouteRules = json['routeRules'];
    if (rawRouteRules is Map) {
      rawRouteRules.forEach((key, value) {
        if (value is Map<String, dynamic>) {
          routeRules[key.toString()] = MockRuleSet.fromJson(value);
        }
      });
    }

    final modelOverrides = <String, Map<String, dynamic>>{};
    final rawOverrides = json['modelOverrides'];
    if (rawOverrides is Map) {
      rawOverrides.forEach((key, value) {
        if (value is Map<String, dynamic>) {
          modelOverrides[key.toString()] = value;
        }
      });
    }

    return MockConfig(
      globalRules: globalRules,
      routeRules: routeRules,
      modelOverrides: modelOverrides,
    );
  }
}

class MockConfigRepository {
  Future<MockConfig> load({
    required String source,
    required String value,
    Map<String, String>? headers,
  }) async {
    final content = await _fetch(source, value, headers);
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('Config must be a JSON object.');
    }
    return MockConfig.fromJson(decoded);
  }

  Future<String> _fetch(
    String source,
    String value,
    Map<String, String>? headers,
  ) async {
    switch (source) {
      case 'url':
        final uri = Uri.parse(value);
        final client = HttpClient();
        final request = await client.getUrl(uri);
        headers?.forEach((key, val) => request.headers.set(key, val));
        final response = await request.close();
        final body = await response.transform(utf8.decoder).join();
        client.close();
        return body;
      case 'file':
        return File(value).readAsString();
      case 'raw':
        return value;
      default:
        throw ArgumentError('Unknown source: $source');
    }
  }
}
