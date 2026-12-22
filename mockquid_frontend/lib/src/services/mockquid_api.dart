import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/model_spec.dart';
import '../models/route_spec.dart';

class MockquidApi {
  MockquidApi(this.baseUrl);

  final String baseUrl;

  Future<void> loadSpec(Map<String, dynamic> payload) async {
    final response = await http.post(
      Uri.parse('$baseUrl/__admin/spec'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode(payload),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('loadSpec failed: ${response.statusCode}');
    }
  }

  Future<List<RouteSpec>> fetchRoutes() async {
    final response = await http.get(Uri.parse('$baseUrl/__admin/routes'));
    if (response.statusCode != 200) {
      return [];
    }
    final data = jsonDecode(response.body);
    if (data is! Map || data['routes'] is! List) {
      return [];
    }
    return (data['routes'] as List)
        .whereType<Map>()
        .map((route) => RouteSpec.fromJson(route.cast<String, dynamic>()))
        .toList();
  }

  Future<String> fetchState() async {
    final response = await http.get(Uri.parse('$baseUrl/__admin/state'));
    if (response.statusCode != 200) {
      throw Exception('fetchState failed: ${response.statusCode}');
    }
    return response.body;
  }

  Future<List<ModelSpec>> fetchModels() async {
    final response = await http.get(Uri.parse('$baseUrl/__admin/models'));
    if (response.statusCode != 200) {
      return [];
    }
    final data = jsonDecode(response.body);
    if (data is! Map || data['models'] is! List) {
      return [];
    }
    return (data['models'] as List)
        .whereType<Map>()
        .map((model) => ModelSpec.fromJson(model.cast<String, dynamic>()))
        .toList();
  }

  Future<void> updateRouteRules(
    String routeKey,
    Map<String, dynamic> payload,
  ) async {
    final response = await http.put(
      Uri.parse(
        '$baseUrl/__admin/rules/route/${Uri.encodeComponent(routeKey)}',
      ),
      headers: {'content-type': 'application/json'},
      body: jsonEncode(payload),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('updateRouteRules failed: ${response.statusCode}');
    }
  }

  Future<void> updateModelOverride(
    String modelName,
    Map<String, dynamic> payload,
  ) async {
    final response = await http.put(
      Uri.parse('$baseUrl/__admin/models/$modelName/override'),
      headers: {'content-type': 'application/json'},
      body: jsonEncode(payload),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('updateModelOverride failed: ${response.statusCode}');
    }
  }
}
