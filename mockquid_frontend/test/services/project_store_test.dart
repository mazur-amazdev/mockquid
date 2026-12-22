import 'package:flutter_test/flutter_test.dart';
import 'package:mockquid/src/models/project.dart';
import 'package:mockquid/src/services/project_store.dart';

void main() {
  group('ProjectStoreState.empty()', () {
    test('has no projects', () {
      final state = ProjectStoreState.empty();
      expect(state.projects, isEmpty);
    });

    test('has null activeProjectId', () {
      expect(ProjectStoreState.empty().activeProjectId, isNull);
    });

    test('has no running project ids', () {
      expect(ProjectStoreState.empty().runningProjectIds, isEmpty);
    });
  });

  group('ProjectStoreState toJson / fromJson', () {
    test('roundtrip preserves all fields', () {
      final project = ProjectModel.empty(id: 'p1', name: 'Test');
      final state = ProjectStoreState(
        projects: [project],
        activeProjectId: 'p1',
        runningProjectIds: ['p1'],
      );

      final decoded = ProjectStoreState.fromJson(state.toJson());

      expect(decoded.projects.length, 1);
      expect(decoded.projects.first.id, 'p1');
      expect(decoded.activeProjectId, 'p1');
      expect(decoded.runningProjectIds, contains('p1'));
    });

    test('toJson includes all keys', () {
      final json = ProjectStoreState.empty().toJson();
      expect(
        json.keys,
        containsAll(['projects', 'activeProjectId', 'runningProjectIds']),
      );
    });

    test('fromJson with empty map returns empty state', () {
      final state = ProjectStoreState.fromJson({});
      expect(state.projects, isEmpty);
      expect(state.activeProjectId, isNull);
      expect(state.runningProjectIds, isEmpty);
    });

    test('fromJson parses multiple projects', () {
      final state = ProjectStoreState.fromJson({
        'projects': [
          ProjectModel.empty(id: 'a', name: 'A').toJson(),
          ProjectModel.empty(id: 'b', name: 'B').toJson(),
        ],
        'activeProjectId': 'a',
        'runningProjectIds': ['b'],
      });

      expect(state.projects.length, 2);
      expect(state.projects.map((p) => p.id), containsAll(['a', 'b']));
      expect(state.activeProjectId, 'a');
      expect(state.runningProjectIds, ['b']);
    });

    test('fromJson with null activeProjectId stays null', () {
      final state = ProjectStoreState.fromJson({
        'projects': [],
        'activeProjectId': null,
        'runningProjectIds': [],
      });
      expect(state.activeProjectId, isNull);
    });
  });

  group('ProjectStoreState legacy migration', () {
    test('fromJson picks up legacy runningProjectId field', () {
      final state = ProjectStoreState.fromJson({
        'projects': [],
        'runningProjectId': 'old-project',
      });
      expect(state.runningProjectIds, contains('old-project'));
    });

    test('deduplicates ids that appear in both legacy and new field', () {
      final state = ProjectStoreState.fromJson({
        'projects': [],
        'runningProjectId': 'p1',
        'runningProjectIds': ['p1', 'p2'],
      });
      final ids = state.runningProjectIds;
      expect(ids.where((id) => id == 'p1').length, 1);
      expect(ids, contains('p2'));
    });

    test('ignores empty legacy runningProjectId', () {
      final state = ProjectStoreState.fromJson({
        'projects': [],
        'runningProjectId': '',
        'runningProjectIds': ['p1'],
      });
      expect(state.runningProjectIds, ['p1']);
    });
  });
}
