class RouteSpec {
  RouteSpec({
    required this.key,
    required this.method,
    required this.pathTemplate,
    required this.responses,
    required this.responseSchemas,
  });

  final String key;
  final String method;
  final String pathTemplate;
  final List<dynamic> responses;
  final Map<String, dynamic> responseSchemas;

  factory RouteSpec.fromJson(Map<String, dynamic> json) {
    return RouteSpec(
      key: (json['key'] ?? '').toString(),
      method: (json['method'] ?? '').toString(),
      pathTemplate: (json['pathTemplate'] ?? '').toString(),
      responses: (json['responses'] as List?) ?? const [],
      responseSchemas:
          (json['responseSchemas'] as Map?)?.cast<String, dynamic>() ??
          const {},
    );
  }
}
