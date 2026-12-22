import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'l10n.dart';

import '../models/project.dart';
import '../services/project_store.dart';
import '../services/screenshot_config.dart';
import '../services/server_manager.dart';
import 'home_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _store = ProjectStore();
  ProjectStoreState _state = ProjectStoreState.empty();
  final _searchController = TextEditingController();
  String _sortMode = 'recent';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (ScreenshotConfig.demoMode) {
      final demoProjects = [
        ProjectModel.empty(
          id: 'demo-1',
          name: 'Payments Sandbox',
        ).copyWith(port: '8080'),
        ProjectModel.empty(
          id: 'demo-2',
          name: 'Inventory API',
        ).copyWith(port: '9090'),
        ProjectModel.empty(
          id: 'demo-3',
          name: 'Customer Portal',
        ).copyWith(port: '7070'),
      ];
      setState(() {
        _state = ProjectStoreState(
          projects: demoProjects,
          activeProjectId: demoProjects.first.id,
          runningProjectIds: [demoProjects[1].id],
        );
        _loading = false;
      });
      return;
    }
    var state = await _store.load();
    final running = ServerManager.instance.runningProjectIds.toSet();
    final filteredRunning = state.runningProjectIds
        .where(running.contains)
        .toList();
    if (filteredRunning.length != state.runningProjectIds.length) {
      state = ProjectStoreState(
        projects: state.projects,
        activeProjectId: state.activeProjectId,
        runningProjectIds: filteredRunning,
      );
      await _store.save(state);
    }
    if (state.projects.isEmpty) {
      final project = ProjectModel.empty(
        id: const Uuid().v4(),
        name: 'Default',
      );
      state = ProjectStoreState(
        projects: [project],
        activeProjectId: project.id,
        runningProjectIds: const [],
      );
      await _store.save(state);
    }
    setState(() {
      _state = state;
      _loading = false;
    });
    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkStaleServers();
      });
    }
  }

  Future<void> _save(ProjectStoreState next) async {
    await _store.save(next);
    setState(() => _state = next);
  }

  Future<void> _checkStaleServers() async {
    final persisted = await ServerManager.instance.loadPersisted();
    if (!mounted || persisted.isEmpty) return;
    final running = ServerManager.instance.runningProjectIds.toSet();
    final stale = persisted.where((entry) {
      return entry.pid > 0 && !running.contains(entry.projectId);
    }).toList();
    if (stale.isEmpty) return;
    final items = stale
        .map((entry) {
          final project = _state.projects.firstWhere(
            (p) => p.id == entry.projectId,
            orElse: () {
              return ProjectModel.empty(
                id: entry.projectId,
                name: 'Unknown project',
              );
            },
          );
          final port = entry.port.isEmpty ? 'unknown' : entry.port;
          return '${project.name} • pid ${entry.pid} • port $port';
        })
        .join('\n');
    final l10n = context.l10n;
    final shouldFree = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.dashboardStaleTitle),
        content: SingleChildScrollView(
          child: Text(l10n.dashboardStaleBody(items)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.dashboardIgnore),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.dashboardStopRelease),
          ),
        ],
      ),
    );
    if (shouldFree == true) {
      final result = await ServerManager.instance.terminatePersisted(stale);
      if (!mounted) return;
      final removedIds = stale.map((e) => e.projectId).toSet();
      final next = ProjectStoreState(
        projects: _state.projects,
        activeProjectId: _state.activeProjectId,
        runningProjectIds: _state.runningProjectIds
            .where((id) => !removedIds.contains(id))
            .toList(),
      );
      await _save(next);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.failed > 0
                ? l10n.dashboardStoppedWithRemaining(
                    result.killed,
                    result.failed,
                  )
                : l10n.dashboardStoppedSummary(result.killed),
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF1E2436),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _createProject() async {
    final nameController = TextEditingController();
    final l10n = context.l10n;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.dashboardCreateProject),
        content: TextField(
          controller: nameController,
          decoration: InputDecoration(labelText: l10n.dashboardProjectName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: Text(l10n.dashboardCancel),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(context).pop(nameController.text.trim()),
            child: Text(l10n.dashboardCreate),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty) return;
    final project = ProjectModel.empty(id: const Uuid().v4(), name: result);
    final next = ProjectStoreState(
      projects: [..._state.projects, project],
      activeProjectId: project.id,
      runningProjectIds: _state.runningProjectIds,
    );
    await _save(next);
  }

  Future<void> _renameProject(ProjectModel project) async {
    final nameController = TextEditingController(text: project.name);
    final l10n = context.l10n;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.dashboardRenameProject),
        content: TextField(
          controller: nameController,
          decoration: InputDecoration(labelText: l10n.dashboardProjectName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: Text(l10n.dashboardCancel),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(context).pop(nameController.text.trim()),
            child: Text(l10n.dashboardSave),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty) return;
    final updated = project.copyWith(name: result);
    final next = ProjectStoreState(
      projects: _state.projects
          .map((p) => p.id == updated.id ? updated : p)
          .toList(),
      activeProjectId: _state.activeProjectId,
      runningProjectIds: _state.runningProjectIds,
    );
    await _save(next);
  }

  Future<void> _deleteProject(ProjectModel project) async {
    if (_state.projects.length <= 1) return;
    final l10n = context.l10n;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.dashboardDeleteProject),
        content: Text(l10n.dashboardDeleteConfirm(project.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.dashboardCancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.dashboardDelete),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final remaining = _state.projects.where((p) => p.id != project.id).toList();
    final next = ProjectStoreState(
      projects: remaining,
      activeProjectId: remaining.first.id,
      runningProjectIds: _state.runningProjectIds
          .where((id) => id != project.id)
          .toList(),
    );
    await _save(next);
  }

  Future<void> _openProject(ProjectModel project) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            HomePage(title: 'Mockquid', initialProjectId: project.id),
      ),
    );
    await _load();
  }

  Future<void> _startProject(ProjectModel project) async {
    try {
      await ServerManager.instance.start(
        projectId: project.id,
        port: project.port,
        onStdout: (_) {},
        onStderr: (_) {},
        onExit: (_) {
          if (!mounted) return;
          final runningIds = _state.runningProjectIds
              .where((id) => id != project.id)
              .toList();
          _save(
            ProjectStoreState(
              projects: _state.projects,
              activeProjectId: _state.activeProjectId,
              runningProjectIds: runningIds,
            ),
          );
        },
      );
      final runningIds = Set<String>.from(_state.runningProjectIds)
        ..add(project.id);
      final next = ProjectStoreState(
        projects: _state.projects,
        activeProjectId: _state.activeProjectId,
        runningProjectIds: runningIds.toList(),
      );
      await _save(next);
    } catch (error) {
      if (!mounted) return;
      debugPrint('Start failed: $error');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message
                : context.l10n.dashboardStartFailed,
          ),
        ),
      );
    }
  }

  Future<void> _stopProject(ProjectModel project) async {
    ServerManager.instance.stop(project.id);
    final runningIds = _state.runningProjectIds
        .where((id) => id != project.id)
        .toList();
    final next = ProjectStoreState(
      projects: _state.projects,
      activeProjectId: _state.activeProjectId,
      runningProjectIds: runningIds,
    );
    await _save(next);
  }

  List<ProjectModel> _filteredProjects() {
    final query = _searchController.text.trim().toLowerCase();
    var list = _state.projects.where((project) {
      if (query.isEmpty) return true;
      return project.name.toLowerCase().contains(query);
    }).toList();
    if (_sortMode == 'name') {
      list.sort((a, b) => a.name.compareTo(b.name));
    } else if (_sortMode == 'running') {
      list.sort((a, b) {
        final aRun = _state.runningProjectIds.contains(a.id);
        final bRun = _state.runningProjectIds.contains(b.id);
        return bRun.toString().compareTo(aRun.toString());
      });
    } else {
      list = list.reversed.toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.dashboardTitle),
        actions: [
          IconButton(
            onPressed: _createProject,
            icon: const Icon(Icons.add),
            tooltip: l10n.dashboardNewProject,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: 260,
                              child: TextField(
                                controller: _searchController,
                                decoration: InputDecoration(
                                  labelText: l10n.dashboardSearch,
                                  prefixIcon: const Icon(Icons.search),
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            DropdownButtonFormField<String>(
                              initialValue: _sortMode,
                              decoration: InputDecoration(
                                labelText: l10n.dashboardSort,
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: 'recent',
                                  child: Text(l10n.dashboardSortRecent),
                                ),
                                DropdownMenuItem(
                                  value: 'name',
                                  child: Text(l10n.dashboardSortName),
                                ),
                                DropdownMenuItem(
                                  value: 'running',
                                  child: Text(l10n.dashboardSortRunning),
                                ),
                              ],
                              onChanged: (value) =>
                                  setState(() => _sortMode = value ?? 'recent'),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: GridView.builder(
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 340,
                                  mainAxisSpacing: 16,
                                  crossAxisSpacing: 16,
                                  childAspectRatio: 1.05,
                                ),
                            itemCount: _filteredProjects().length + 1,
                            itemBuilder: (context, index) {
                              if (index == 0) {
                                return _AddProjectCard(onTap: _createProject);
                              }
                              final project = _filteredProjects()[index - 1];
                              final isRunning = _state.runningProjectIds
                                  .contains(project.id);
                              return Card(
                                child: InkWell(
                                  onTap: () => _openProject(project),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                project.name,
                                                style: Theme.of(
                                                  context,
                                                ).textTheme.titleLarge,
                                              ),
                                            ),
                                            PopupMenuButton<String>(
                                              onSelected: (value) {
                                                if (value == 'rename') {
                                                  _renameProject(project);
                                                } else if (value == 'delete') {
                                                  _deleteProject(project);
                                                }
                                              },
                                              itemBuilder: (context) => [
                                                PopupMenuItem(
                                                  value: 'rename',
                                                  child: Text(
                                                    l10n.dashboardRename,
                                                  ),
                                                ),
                                                PopupMenuItem(
                                                  value: 'delete',
                                                  child: Text(
                                                    l10n.dashboardDelete,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        _StatusPill(
                                          label: isRunning
                                              ? l10n.dashboardRunning
                                              : l10n.dashboardStopped,
                                          color: isRunning
                                              ? const Color(0xFF22E6D8)
                                              : Colors.white24,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          l10n.dashboardPortLabel(project.port),
                                          style: Theme.of(
                                            context,
                                          ).textTheme.bodyMedium,
                                        ),
                                        const Spacer(),
                                        Row(
                                          children: [
                                            ElevatedButton(
                                              onPressed: isRunning
                                                  ? () => _stopProject(project)
                                                  : () =>
                                                        _startProject(project),
                                              child: Text(
                                                isRunning
                                                    ? l10n.dashboardStop
                                                    : l10n.dashboardStart,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            OutlinedButton(
                                              onPressed: () =>
                                                  _openProject(project),
                                              child: Text(l10n.dashboardOpen),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _AddProjectCard extends StatelessWidget {
  const _AddProjectCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.add_circle_outline, size: 32),
              const SizedBox(height: 8),
              Text(l10n.dashboardAddProject),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}
