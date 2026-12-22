import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/project.dart';

class ProjectStore {
  ProjectStore();

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}mockquid_projects.json');
  }

  Future<ProjectStoreState> load() async {
    final file = await _file();
    if (!await file.exists()) {
      return ProjectStoreState.empty();
    }
    final raw = await file.readAsString();
    if (raw.isEmpty) return ProjectStoreState.empty();
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic>) return ProjectStoreState.empty();
    return ProjectStoreState.fromJson(data);
  }

  Future<void> save(ProjectStoreState state) async {
    final file = await _file();
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(state.toJson()));
  }
}

class ProjectStoreState {
  ProjectStoreState({
    required this.projects,
    required this.activeProjectId,
    required this.runningProjectIds,
  });

  final List<ProjectModel> projects;
  final String? activeProjectId;
  final List<String> runningProjectIds;

  factory ProjectStoreState.empty() {
    return ProjectStoreState(
      projects: [],
      activeProjectId: null,
      runningProjectIds: const [],
    );
  }

  factory ProjectStoreState.fromJson(Map<String, dynamic> json) {
    final list =
        (json['projects'] as List?)
            ?.whereType<Map>()
            .map((e) => ProjectModel.fromJson(e.cast<String, dynamic>()))
            .toList() ??
        <ProjectModel>[];
    final runningIds = <String>{};
    final runningList = json['runningProjectIds'];
    if (runningList is List) {
      for (final id in runningList) {
        if (id != null) runningIds.add(id.toString());
      }
    }
    final legacy = json['runningProjectId'];
    if (legacy != null && legacy.toString().isNotEmpty) {
      runningIds.add(legacy.toString());
    }
    return ProjectStoreState(
      projects: list,
      activeProjectId: json['activeProjectId']?.toString(),
      runningProjectIds: runningIds.toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'projects': projects.map((p) => p.toJson()).toList(),
      'activeProjectId': activeProjectId,
      'runningProjectIds': runningProjectIds,
    };
  }
}
