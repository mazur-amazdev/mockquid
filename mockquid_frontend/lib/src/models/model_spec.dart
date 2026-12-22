class ModelSpec {
  ModelSpec({
    required this.name,
    required this.schema,
    required this.overrideValues,
  });

  final String name;
  final Map<String, dynamic> schema;
  final Map<String, dynamic> overrideValues;

  factory ModelSpec.fromJson(Map<String, dynamic> json) {
    final schema = json['schema'] is Map
        ? (json['schema'] as Map).map(
            (key, value) => MapEntry(key.toString(), value),
          )
        : <String, dynamic>{};
    final overrideValues = json['override'] is Map
        ? (json['override'] as Map).map(
            (key, value) => MapEntry(key.toString(), value),
          )
        : <String, dynamic>{};
    return ModelSpec(
      name: (json['name'] ?? '').toString(),
      schema: schema,
      overrideValues: overrideValues,
    );
  }
}
