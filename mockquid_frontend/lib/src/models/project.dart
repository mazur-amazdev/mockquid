class ProjectModel {
  ProjectModel({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.port,
    required this.specSource,
    required this.specValue,
    required this.urlHeaders,
    required this.globalRules,
    required this.routeRules,
    required this.modelOverrides,
    required this.configRepoPath,
    required this.configRemoteUrl,
  });

  final String id;
  final String name;
  final String createdAt;
  final String port;
  final String specSource; // file | raw | url
  final String specValue;
  final Map<String, String> urlHeaders;
  final Map<String, dynamic> globalRules;
  final Map<String, Map<String, dynamic>> routeRules;
  final Map<String, Map<String, dynamic>> modelOverrides;
  final String configRepoPath;
  final String configRemoteUrl;

  factory ProjectModel.empty({required String id, required String name}) {
    return ProjectModel(
      id: id,
      name: name,
      createdAt: DateTime.now().toUtc().toIso8601String(),
      port: '8080',
      specSource: 'file',
      specValue: '',
      urlHeaders: {},
      globalRules: {},
      routeRules: {},
      modelOverrides: {},
      configRepoPath: '',
      configRemoteUrl: '',
    );
  }

  ProjectModel copyWith({
    String? name,
    String? port,
    String? specSource,
    String? specValue,
    Map<String, String>? urlHeaders,
    Map<String, dynamic>? globalRules,
    Map<String, Map<String, dynamic>>? routeRules,
    Map<String, Map<String, dynamic>>? modelOverrides,
    String? configRepoPath,
    String? configRemoteUrl,
  }) {
    return ProjectModel(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      port: port ?? this.port,
      specSource: specSource ?? this.specSource,
      specValue: specValue ?? this.specValue,
      urlHeaders: urlHeaders ?? this.urlHeaders,
      globalRules: globalRules ?? this.globalRules,
      routeRules: routeRules ?? this.routeRules,
      modelOverrides: modelOverrides ?? this.modelOverrides,
      configRepoPath: configRepoPath ?? this.configRepoPath,
      configRemoteUrl: configRemoteUrl ?? this.configRemoteUrl,
    );
  }

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    return ProjectModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Untitled',
      createdAt:
          json['createdAt']?.toString() ??
          DateTime.now().toUtc().toIso8601String(),
      port: json['port']?.toString() ?? '8080',
      specSource: json['specSource']?.toString() ?? 'file',
      specValue: json['specValue']?.toString() ?? '',
      urlHeaders:
          (json['urlHeaders'] as Map?)?.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          ) ??
          <String, String>{},
      globalRules:
          (json['globalRules'] as Map?)?.map(
            (key, value) => MapEntry(key.toString(), value),
          ) ??
          <String, dynamic>{},
      routeRules:
          (json['routeRules'] as Map?)?.map(
            (key, value) => MapEntry(
              key.toString(),
              (value as Map?)?.map((k, v) => MapEntry(k.toString(), v)) ??
                  <String, dynamic>{},
            ),
          ) ??
          <String, Map<String, dynamic>>{},
      modelOverrides:
          (json['modelOverrides'] as Map?)?.map(
            (key, value) => MapEntry(
              key.toString(),
              (value as Map?)?.map((k, v) => MapEntry(k.toString(), v)) ??
                  <String, dynamic>{},
            ),
          ) ??
          <String, Map<String, dynamic>>{},
      configRepoPath: json['configRepoPath']?.toString() ?? '',
      configRemoteUrl: json['configRemoteUrl']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'createdAt': createdAt,
      'port': port,
      'specSource': specSource,
      'specValue': specValue,
      'urlHeaders': urlHeaders,
      'globalRules': globalRules,
      'routeRules': routeRules,
      'modelOverrides': modelOverrides,
      'configRepoPath': configRepoPath,
      'configRemoteUrl': configRemoteUrl,
    };
  }
}
