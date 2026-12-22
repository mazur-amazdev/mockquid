import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mockquid/l10n/app_localizations.dart';
import 'package:uuid/uuid.dart';
import '../models/project.dart';
import '../models/route_spec.dart';
import '../models/model_spec.dart';
import '../services/mockquid_api.dart';
import '../services/project_store.dart';
import '../services/server_manager.dart';
import '../services/screenshot_config.dart';
import 'rule_editor_dialog.dart';
import 'model_override_dialog.dart';

enum SpecSource { file, raw, url }

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.title,
    this.initialProjectId,
    this.demoMode = false,
  });

  final String title;
  final String? initialProjectId;
  final bool demoMode;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _scrollController = ScrollController();
  final _routesHeaderKey = GlobalKey();
  final _modelsHeaderKey = GlobalKey();
  final _portController = TextEditingController(text: '8080');
  final _rawSpecController = TextEditingController();
  final _urlController = TextEditingController();
  final _configRepoController = TextEditingController();
  final _configRemoteController = TextEditingController();
  final List<_HeaderField> _headerFields = [];
  final List<RouteSpec> _routes = [];
  final List<ModelSpec> _models = [];

  final _serverManager = ServerManager.instance;
  final _projectStore = ProjectStore();
  ProjectStoreState _projectState = ProjectStoreState.empty();
  ProjectModel? _activeProject;

  SpecSource _specSource = SpecSource.file;
  String? _filePath;
  bool _loading = false;
  String? _lastState;
  String _routeFilter = '';
  String _modelFilter = '';
  bool _routesOnlyOverrides = false;
  bool _modelsOnlyOverrides = false;
  bool _routesExpanded = true;
  bool _modelsExpanded = false;
  Map<String, Map<String, dynamic>> _routeRules = {};
  Map<String, Map<String, dynamic>> _modelOverrides = {};

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _portController.dispose();
    _rawSpecController.dispose();
    _urlController.dispose();
    _configRepoController.dispose();
    _configRemoteController.dispose();
    for (final field in _headerFields) {
      field.dispose();
    }
    super.dispose();
  }

  String get _baseUrl => 'http://localhost:${_portController.text}';

  MockquidApi get _api => MockquidApi(_baseUrl);

  void _addLog(String message) {
    debugPrint(message);
  }

  Future<void> _startServer() async {
    final projectId = _activeProject?.id ?? 'default';
    if (_serverManager.isRunningFor(projectId)) {
      _addLog('Server already running for this project.');
      return;
    }
    setState(() => _loading = true);
    try {
      await _serverManager.start(
        projectId: projectId,
        port: _portController.text.trim(),
        onStdout: (line) {
          _addLog('[stdout] $line');
        },
        onStderr: (line) {
          _addLog('[stderr] $line');
        },
        onExit: (code) {
          _addLog('Server exited with code $code.');
          _setRunningProject(projectId, false);
          if (mounted) {
            setState(() {});
          }
        },
      );
      _addLog('Server started.');
      _setRunningProject(projectId, true);
      setState(() {});
    } catch (error) {
      _addLog('Server failed to start: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError ? error.message : 'Server failed to start.',
            ),
          ),
        );
      }
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _stopServer() async {
    final projectId = _activeProject?.id ?? 'default';
    _serverManager.stop(projectId);
    _setRunningProject(projectId, false);
    setState(() {});
    _addLog('Server stopped.');
  }

  Future<void> _pickSpecFile() async {
    final result = await FilePicker.platform.pickFiles();
    if (result == null || result.files.isEmpty) return;
    setState(() => _filePath = result.files.single.path);
  }

  Future<void> _loadSpec() async {
    setState(() => _loading = true);
    try {
      final payload = _buildSpecPayload();
      if (payload == null) {
        _addLog('Spec payload missing.');
        return;
      }
      await _api.loadSpec(payload);
      await _saveActiveProject();
      _addLog('Spec loaded.');
      await _fetchRoutes();
      await _fetchState();
      await _fetchModels();
    } catch (error) {
      _addLog('Failed to load spec.');
    } finally {
      setState(() => _loading = false);
    }
  }

  Map<String, dynamic>? _buildSpecPayload() {
    switch (_specSource) {
      case SpecSource.file:
        if (_filePath == null || _filePath!.isEmpty) return null;
        return {'source': 'file', 'value': _filePath};
      case SpecSource.raw:
        final raw = _rawSpecController.text.trim();
        if (raw.isEmpty) return null;
        return {'source': 'raw', 'value': raw};
      case SpecSource.url:
        final url = _urlController.text.trim();
        if (url.isEmpty) return null;
        final headers = _collectHeaderMap();
        return {
          'source': 'url',
          'value': url,
          if (headers.isNotEmpty) 'headers': headers,
        };
    }
  }

  Map<String, String> _collectHeaderMap() {
    final result = <String, String>{};
    for (final field in _headerFields) {
      final key = field.keyController.text.trim();
      final value = field.valueController.text.trim();
      if (key.isEmpty) continue;
      result[key] = value;
    }
    return result;
  }

  Future<void> _fetchRoutes() async {
    setState(() => _loading = true);
    try {
      final routes = await _api.fetchRoutes();
      _routes
        ..clear()
        ..addAll(routes);
      _addLog('Routes loaded: ${routes.length}.');
    } catch (error) {
      _addLog('Failed to load routes.');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _fetchState() async {
    setState(() => _loading = true);
    try {
      _lastState = await _api.fetchState();
      _addLog('State loaded.');
    } catch (error) {
      _addLog('Failed to load state.');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _fetchModels() async {
    setState(() => _loading = true);
    try {
      final models = await _api.fetchModels();
      _models
        ..clear()
        ..addAll(models);
      _addLog('Models loaded: ${models.length}.');
    } catch (error) {
      _addLog('Failed to load models.');
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _tryAutoReconnect() async {
    try {
      final rawState = await _api.fetchState();
      final routes = await _api.fetchRoutes();
      final models = await _api.fetchModels();
      if (!mounted) return;
      setState(() {
        _lastState = rawState;
        _routes
          ..clear()
          ..addAll(routes);
        _models
          ..clear()
          ..addAll(models);
      });
      _addLog('Auto-reconnected to running server.');
    } catch (_) {
      // Server not running or not ready; nothing to do.
    }
  }

  Future<void> _openRouteRulesEditor(RouteSpec route) async {
    final initial = _routeRules[route.key] ?? const <String, dynamic>{};
    final payload = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (context) =>
          RuleEditorDialog(routeKey: route.key, initialRules: initial),
    );
    if (payload == null) return;
    try {
      await _api.updateRouteRules(route.key, payload);
      _routeRules[route.key] = payload;
      await _saveActiveProject();
      _addLog('Route rules saved.');
    } catch (error) {
      _addLog('Failed to update rules.');
    }
  }

  Future<void> _openModelOverrideEditor(ModelSpec model) async {
    final result = await showDialog<Map<String, dynamic>?>(
      context: context,
      builder: (context) {
        return ModelOverrideDialog(
          modelName: model.name,
          schema: model.schema,
          initialOverride: model.overrideValues,
        );
      },
    );
    if (result == null) return;
    try {
      await _api.updateModelOverride(model.name, result);
      _modelOverrides[model.name] = result;
      await _saveActiveProject();
      _addLog('Model override saved.');
    } catch (error) {
      _addLog('Failed to update model override.');
    }
  }

  TextStyle _mono(BuildContext context) {
    return GoogleFonts.jetBrainsMono(
      textStyle: Theme.of(context).textTheme.bodySmall,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/mockquid_icon_256.png', width: 28, height: 28),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.title),
                Text(
                  l10n.homeTagline,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: _saveActiveProject,
            icon: const Icon(Icons.save),
            label: Text(l10n.homeSave),
          ),
          IconButton(
            onPressed: _openConfigShareDialog,
            icon: const Icon(Icons.cloud_sync),
            tooltip: 'Config sharing',
          ),
        ],
      ),
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sectionTitle(l10n.homeSectionServer),
                  _buildServerCard(),
                  const SizedBox(height: 16),
                  _sectionTitle(l10n.homeSectionSpec),
                  _buildSpecCard(),
                  const SizedBox(height: 16),
                  _sectionTitle(l10n.homeSectionStatus),
                  _buildStatusCard(),
                ],
              ),
            ),
          ),
          ..._routesSectionSlivers(),
          ..._modelsSectionSlivers(),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(text, style: Theme.of(context).textTheme.titleLarge);
  }

  Future<void> _openConfigShareDialog() async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Config Sharing'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(child: _buildConfigShareForm()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildConfigShareForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: _configRepoController,
          decoration: InputDecoration(
            labelText: 'Config repo path',
            suffixIcon: IconButton(
              onPressed: _pickConfigRepo,
              icon: const Icon(Icons.folder_open),
              tooltip: 'Choose folder',
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _configRemoteController,
          decoration: const InputDecoration(labelText: 'Origin remote URL'),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            TextButton(
              onPressed: () async {
                final ok = await _ensureGitRemote();
                if (ok) {
                  await _saveActiveProject();
                  _addLog('Origin remote set.');
                }
              },
              child: const Text('Add/Update Origin'),
            ),
            TextButton(onPressed: _gitFetch, child: const Text('Fetch')),
            TextButton(
              onPressed: _gitPullConfig,
              child: const Text('Pull Config'),
            ),
            ElevatedButton(
              onPressed: _gitPushConfig,
              child: const Text('Push Config'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _loadProjects() async {
    if (widget.demoMode) {
      final demoProject =
          ProjectModel.empty(id: 'demo-home', name: 'Marketing Demo').copyWith(
            port: '8080',
            specSource: 'file',
            specValue: 'johndoe/desktop/test.json',
          );
      final demoState = ProjectStoreState(
        projects: [
          demoProject,
          ProjectModel.empty(
            id: 'demo-alt',
            name: 'Staging API',
          ).copyWith(port: '9090'),
        ],
        activeProjectId: demoProject.id,
        runningProjectIds: const ['demo-alt'],
      );
      setState(() {
        _projectState = demoState;
        _setActiveProject(demoProject.id);
        _routesExpanded = true;
        _modelsExpanded = true;
        _routes
          ..clear()
          ..addAll([
            RouteSpec(
              key: 'customers.list',
              method: 'GET',
              pathTemplate: '/v1/customers',
              responses: const [200],
              responseSchemas: {
                '200': {
                  'name': 'CustomerList',
                  'type': 'object',
                  'properties': {
                    'data': {
                      'type': 'array',
                      'items': {
                        'name': 'Customer',
                        'type': 'object',
                        'properties': {
                          'id': {'type': 'string'},
                          'name': {'type': 'string'},
                          'email': {'type': 'string'},
                          'tier': {
                            'type': 'string',
                            'enum': ['free', 'pro', 'enterprise'],
                          },
                        },
                        'required': ['id', 'name', 'email'],
                      },
                    },
                    'nextCursor': {'type': 'string', 'nullable': true},
                  },
                  'required': ['data'],
                },
              },
            ),
            RouteSpec(
              key: 'orders.create',
              method: 'POST',
              pathTemplate: '/v1/orders',
              responses: const [201],
              responseSchemas: {
                '201': {
                  'name': 'Order',
                  'type': 'object',
                  'properties': {
                    'id': {'type': 'string'},
                    'status': {
                      'type': 'string',
                      'enum': ['created', 'processing', 'fulfilled'],
                    },
                    'total': {'type': 'number', 'format': 'double'},
                    'items': {
                      'type': 'array',
                      'items': {'name': 'OrderItem', 'type': 'object'},
                    },
                  },
                  'required': ['id', 'status', 'total'],
                },
              },
            ),
            RouteSpec(
              key: 'health.check',
              method: 'GET',
              pathTemplate: '/v1/health',
              responses: const [200],
              responseSchemas: {
                '200': {
                  'name': 'HealthStatus',
                  'type': 'object',
                  'properties': {
                    'status': {
                      'type': 'string',
                      'enum': ['ok'],
                    },
                    'uptime': {'type': 'number', 'format': 'double'},
                  },
                  'required': ['status'],
                },
              },
            ),
          ]);
        _models
          ..clear()
          ..addAll([
            ModelSpec(
              name: 'Customer',
              schema: {
                'type': 'object',
                'properties': {
                  'id': {'type': 'string'},
                  'name': {'type': 'string'},
                  'email': {'type': 'string'},
                  'tier': {
                    'type': 'string',
                    'enum': ['free', 'pro', 'enterprise'],
                  },
                  'createdAt': {'type': 'string', 'format': 'date-time'},
                },
                'required': ['id', 'name', 'email'],
              },
              overrideValues: const {},
            ),
            ModelSpec(
              name: 'Order',
              schema: {
                'type': 'object',
                'properties': {
                  'id': {'type': 'string'},
                  'status': {
                    'type': 'string',
                    'enum': ['created', 'processing', 'fulfilled'],
                  },
                  'total': {'type': 'number', 'format': 'double'},
                  'items': {
                    'type': 'array',
                    'items': {'name': 'OrderItem', 'type': 'object'},
                  },
                },
                'required': ['id', 'status', 'total'],
              },
              overrideValues: const {},
            ),
            ModelSpec(
              name: 'OrderItem',
              schema: {
                'type': 'object',
                'properties': {
                  'sku': {'type': 'string'},
                  'name': {'type': 'string'},
                  'quantity': {'type': 'integer'},
                  'price': {'type': 'number', 'format': 'double'},
                },
                'required': ['sku', 'name', 'quantity'],
              },
              overrideValues: const {},
            ),
          ]);
        _routeRules = {
          'customers.list': {
            'fixedDelayMs': 120,
            'failureRate': 0.05,
            'forceStatus': 200,
            'fixedBody': {'data': []},
          },
        };
        _modelOverrides = {
          'Customer': {
            'name': 'Ada Lovelace',
            'email': 'ada@mockquid.dev',
            'tier': 'enterprise',
          },
        };
        _lastState = '{"spec":"loaded","routes":3,"models":3}';
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showScreenshotDialogIfNeeded();
        _scrollForScreenshot();
      });
      return;
    }
    var state = await _projectStore.load();
    final running = _serverManager.runningProjectIds.toSet();
    final filteredRunning = state.runningProjectIds
        .where(running.contains)
        .toList();
    if (filteredRunning.length != state.runningProjectIds.length) {
      state = ProjectStoreState(
        projects: state.projects,
        activeProjectId: state.activeProjectId,
        runningProjectIds: filteredRunning,
      );
      await _projectStore.save(state);
    }
    if (state.projects.isEmpty) {
      final project = ProjectModel.empty(
        id: const Uuid().v4(),
        name: 'Default',
      );
      final next = ProjectStoreState(
        projects: [project],
        activeProjectId: project.id,
        runningProjectIds: const [],
      );
      await _projectStore.save(next);
      setState(() {
        _projectState = next;
        _setActiveProject(project.id);
      });
      return;
    }
    setState(() {
      _projectState = state;
      final activeId =
          widget.initialProjectId ??
          state.activeProjectId ??
          state.projects.first.id;
      _setActiveProject(activeId);
    });
    if (widget.demoMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showScreenshotDialogIfNeeded();
        _scrollForScreenshot();
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tryAutoReconnect();
      });
    }
  }

  Future<void> _scrollForScreenshot() async {
    if (!widget.demoMode) return;
    final scroll = ScreenshotConfig.scroll;
    if (scroll != 'routes_models') return;
    if (!mounted) return;
    final routesContext = _routesHeaderKey.currentContext;
    if (routesContext != null) {
      await Scrollable.ensureVisible(
        routesContext,
        duration: const Duration(milliseconds: 350),
        alignment: 0.1,
        curve: Curves.easeOutCubic,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final modelsContext = _modelsHeaderKey.currentContext;
    if (modelsContext != null && modelsContext.mounted) {
      await Scrollable.ensureVisible(
        modelsContext,
        duration: const Duration(milliseconds: 350),
        alignment: 0.1,
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _showScreenshotDialogIfNeeded() async {
    if (!widget.demoMode) return;
    final dialog = ScreenshotConfig.dialog;
    if (dialog == null) return;
    if (!mounted) return;
    if (dialog == 'route_rules' && _routes.isNotEmpty) {
      _openRouteRulesEditor(_routes.first);
      return;
    }
    if (dialog == 'model_override' && _models.isNotEmpty) {
      _openModelOverrideEditor(_models.first);
    }
  }

  void _setActiveProject(String projectId) {
    final project = _projectState.projects.firstWhere(
      (p) => p.id == projectId,
      orElse: () => _projectState.projects.first,
    );
    _activeProject = project;
    _portController.text = project.port;
    _specSource = _specSourceFromString(project.specSource);
    _rawSpecController.text = _specSource == SpecSource.raw
        ? project.specValue
        : '';
    _urlController.text = _specSource == SpecSource.url
        ? project.specValue
        : '';
    _filePath = _specSource == SpecSource.file ? project.specValue : null;
    _setHeaderFieldsFromMap(project.urlHeaders);
    _routeRules = Map<String, Map<String, dynamic>>.from(project.routeRules);
    _modelOverrides = Map<String, Map<String, dynamic>>.from(
      project.modelOverrides,
    );
    _configRepoController.text = project.configRepoPath;
    _configRemoteController.text = project.configRemoteUrl;
  }

  SpecSource _specSourceFromString(String value) {
    switch (value) {
      case 'raw':
        return SpecSource.raw;
      case 'url':
        return SpecSource.url;
      case 'file':
      default:
        return SpecSource.file;
    }
  }

  String _specSourceToString(SpecSource source) {
    switch (source) {
      case SpecSource.raw:
        return 'raw';
      case SpecSource.url:
        return 'url';
      case SpecSource.file:
        return 'file';
    }
  }

  void _setHeaderFieldsFromMap(Map<String, String> headers) {
    for (final field in _headerFields) {
      field.dispose();
    }
    _headerFields.clear();
    if (headers.isEmpty) {
      _headerFields.add(_HeaderField());
      return;
    }
    for (final entry in headers.entries) {
      final field = _HeaderField();
      field.keyController.text = entry.key;
      field.valueController.text = entry.value;
      _headerFields.add(field);
    }
  }

  Future<void> _saveProjects() async {
    await _projectStore.save(_projectState);
  }

  Future<void> _saveActiveProject() async {
    if (_activeProject == null) return;
    final updated = _activeProject!.copyWith(
      port: _portController.text.trim(),
      specSource: _specSourceToString(_specSource),
      specValue: _specValueFromState(),
      urlHeaders: _collectHeaderMap(),
      routeRules: _routeRules,
      modelOverrides: _modelOverrides,
      configRepoPath: _configRepoController.text.trim(),
      configRemoteUrl: _configRemoteController.text.trim(),
    );
    final projects = _projectState.projects.map((project) {
      return project.id == updated.id ? updated : project;
    }).toList();
    _projectState = ProjectStoreState(
      projects: projects,
      activeProjectId: updated.id,
      runningProjectIds: _projectState.runningProjectIds,
    );
    _activeProject = updated;
    await _saveProjects();
  }

  Future<void> _pickConfigRepo() async {
    final dir = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Select config repository',
    );
    if (dir == null || dir.isEmpty) return;
    setState(() => _configRepoController.text = dir);
  }

  Future<File?> _writeConfigToRepo() async {
    if (_activeProject == null) return null;
    final repoPath = _configRepoController.text.trim();
    if (repoPath.isEmpty) {
      _addLog('Config repo path missing.');
      return null;
    }
    final project = Map<String, dynamic>.from(_activeProject!.toJson());
    project.remove('id');
    project.remove('createdAt');
    if (project['specSource'] == 'file') {
      final filePath = project['specValue']?.toString() ?? '';
      if (filePath.isNotEmpty) {
        final file = File(filePath);
        if (await file.exists()) {
          project['specSource'] = 'raw';
          project['specValue'] = await file.readAsString();
        }
      }
    }
    final payload = {
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'git': {'remote': _configRemoteController.text.trim()},
      'project': project,
    };
    const encoder = JsonEncoder.withIndent('  ');
    final file = File('$repoPath${Platform.pathSeparator}mockquid.config.json');
    await file.parent.create(recursive: true);
    await file.writeAsString(encoder.convert(payload));
    return file;
  }

  Future<bool> _ensureGitRemote() async {
    final repoPath = _configRepoController.text.trim();
    if (repoPath.isEmpty) {
      _addLog('Config repo path missing.');
      return false;
    }
    final desired = _configRemoteController.text.trim();
    final current = await _runGit(['remote', 'get-url', 'origin'], repoPath);
    if (current.exitCode == 0) {
      final url = (current.stdout ?? '').toString().trim();
      if (desired.isNotEmpty && url != desired) {
        final setResult = await _runGit([
          'remote',
          'set-url',
          'origin',
          desired,
        ], repoPath);
        if (setResult.exitCode != 0) return false;
      }
      return true;
    }
    if (desired.isEmpty) {
      _addLog('Remote URL missing. Add origin first.');
      return false;
    }
    final addResult = await _runGit([
      'remote',
      'add',
      'origin',
      desired,
    ], repoPath);
    return addResult.exitCode == 0;
  }

  Future<String> _currentBranch(String repoPath) async {
    final result = await _runGit([
      'rev-parse',
      '--abbrev-ref',
      'HEAD',
    ], repoPath);
    if (result.exitCode != 0) return 'main';
    final branch = (result.stdout ?? '').toString().trim();
    return branch.isEmpty ? 'main' : branch;
  }

  Future<void> _gitFetch() async {
    final repoPath = _configRepoController.text.trim();
    if (!await _ensureGitRemote()) return;
    await _runGit(['fetch', 'origin'], repoPath);
  }

  Future<void> _gitPullConfig() async {
    final repoPath = _configRepoController.text.trim();
    if (!await _ensureGitRemote()) return;
    await _runGit(['fetch', 'origin'], repoPath);
    final branch = await _currentBranch(repoPath);
    final result = await _runGit([
      'checkout',
      'origin/$branch',
      '--',
      'mockquid.config.json',
    ], repoPath);
    if (result.exitCode != 0) return;
    await _applyConfigFromRepo();
  }

  Future<void> _gitPushConfig() async {
    final repoPath = _configRepoController.text.trim();
    if (!await _ensureGitRemote()) return;
    final file = await _writeConfigToRepo();
    if (file == null) return;
    await _runGit(['add', 'mockquid.config.json'], repoPath);
    final status = await _runGit([
      'status',
      '--porcelain',
      '--',
      'mockquid.config.json',
    ], repoPath);
    final hasChanges = (status.stdout ?? '').toString().trim().isNotEmpty;
    if (!hasChanges) {
      _addLog('No config changes to push.');
      return;
    }
    final commit = await _runGit([
      'commit',
      '-m',
      'Update mockquid config',
    ], repoPath);
    if (commit.exitCode != 0) return;
    final branch = await _currentBranch(repoPath);
    await _runGit(['push', 'origin', branch], repoPath);
  }

  Future<void> _applyConfigFromRepo() async {
    if (_activeProject == null) return;
    final repoPath = _configRepoController.text.trim();
    if (repoPath.isEmpty) return;
    final file = File('$repoPath${Platform.pathSeparator}mockquid.config.json');
    if (!await file.exists()) {
      _addLog('mockquid.config.json not found.');
      return;
    }
    final raw = await file.readAsString();
    final json = jsonDecode(raw);
    if (json is! Map<String, dynamic>) return;
    final project = json['project'];
    if (project is! Map) return;
    final projectJson = project.cast<String, dynamic>();
    final updated = _activeProject!.copyWith(
      name: projectJson['name']?.toString() ?? _activeProject!.name,
      port: projectJson['port']?.toString() ?? _activeProject!.port,
      specSource:
          projectJson['specSource']?.toString() ?? _activeProject!.specSource,
      specValue:
          projectJson['specValue']?.toString() ?? _activeProject!.specValue,
      urlHeaders:
          (projectJson['urlHeaders'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          ) ??
          _activeProject!.urlHeaders,
      globalRules:
          (projectJson['globalRules'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), v),
          ) ??
          _activeProject!.globalRules,
      routeRules:
          (projectJson['routeRules'] as Map?)?.map(
            (k, v) => MapEntry(
              k.toString(),
              (v as Map?)?.map((rk, rv) => MapEntry(rk.toString(), rv)) ??
                  <String, dynamic>{},
            ),
          ) ??
          _activeProject!.routeRules,
      modelOverrides:
          (projectJson['modelOverrides'] as Map?)?.map(
            (k, v) => MapEntry(
              k.toString(),
              (v as Map?)?.map((rk, rv) => MapEntry(rk.toString(), rv)) ??
                  <String, dynamic>{},
            ),
          ) ??
          _activeProject!.modelOverrides,
    );
    final projects = _projectState.projects.map((project) {
      return project.id == updated.id ? updated : project;
    }).toList();
    setState(() {
      _projectState = ProjectStoreState(
        projects: projects,
        activeProjectId: updated.id,
        runningProjectIds: _projectState.runningProjectIds,
      );
      _setActiveProject(updated.id);
    });
    final git = json['git'];
    if (git is Map) {
      final remote = git['remote']?.toString() ?? '';
      if (remote.isNotEmpty) {
        _configRemoteController.text = remote;
      }
    }
    await _saveProjects();
    _addLog('Config pulled and applied.');
  }

  Future<ProcessResult> _runGit(List<String> args, String repoPath) async {
    try {
      final result = await Process.run('git', args, workingDirectory: repoPath);
      if (result.exitCode != 0) {
        _addLog('git ${args.join(' ')} failed: ${result.stderr}');
      }
      return result;
    } catch (error) {
      _addLog('git ${args.join(' ')} failed: $error');
      return ProcessResult(0, 1, '', '$error');
    }
  }

  void _setRunningProject(String projectId, bool isRunning) {
    final runningIds = Set<String>.from(_projectState.runningProjectIds);
    if (isRunning) {
      runningIds.add(projectId);
    } else {
      runningIds.remove(projectId);
    }
    _projectState = ProjectStoreState(
      projects: _projectState.projects,
      activeProjectId: _projectState.activeProjectId,
      runningProjectIds: runningIds.toList(),
    );
    _saveProjects();
  }

  String _specValueFromState() {
    switch (_specSource) {
      case SpecSource.raw:
        return _rawSpecController.text.trim();
      case SpecSource.url:
        return _urlController.text.trim();
      case SpecSource.file:
        return _filePath ?? '';
    }
  }

  SliverToBoxAdapter _sectionSpacer() {
    return const SliverToBoxAdapter(child: SizedBox(height: 16));
  }

  SliverToBoxAdapter _buildSectionHeader({
    Key? headerKey,
    required String title,
    required bool expanded,
    required VoidCallback onToggle,
  }) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Card(
          child: ListTile(
            key: headerKey,
            onTap: onToggle,
            title: Text(title, style: Theme.of(context).textTheme.titleLarge),
            trailing: Icon(expanded ? Icons.expand_less : Icons.expand_more),
          ),
        ),
      ),
    );
  }

  SliverToBoxAdapter _buildRoutesFilter() {
    final l10n = AppLocalizations.of(context)!;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  decoration: InputDecoration(
                    labelText: l10n.homeFilterRoutes,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (value) => setState(() => _routeFilter = value),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.homeFilterOverridesOnly),
                  value: _routesOnlyOverrides,
                  onChanged: (value) =>
                      setState(() => _routesOnlyOverrides = value),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  SliverToBoxAdapter _buildModelsFilter() {
    final l10n = AppLocalizations.of(context)!;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  decoration: InputDecoration(
                    labelText: l10n.homeFilterModels,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (value) => setState(() => _modelFilter = value),
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.homeFilterOverridesOnly),
                  value: _modelsOnlyOverrides,
                  onChanged: (value) =>
                      setState(() => _modelsOnlyOverrides = value),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  SliverToBoxAdapter _buildEmptyListNotice(String message) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(message),
          ),
        ),
      ),
    );
  }

  SliverList _buildRoutesList(List<RouteSpec> filtered) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) => _buildRouteTile(filtered[index]),
        childCount: filtered.length,
      ),
    );
  }

  SliverList _buildModelsList(List<ModelSpec> filtered) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) => _buildModelTile(filtered[index]),
        childCount: filtered.length,
      ),
    );
  }

  List<RouteSpec> _filteredRoutes() {
    return _routes.where((route) {
      if (_routesOnlyOverrides && !_hasRouteOverride(route.key)) {
        return false;
      }
      if (_routeFilter.trim().isEmpty) return true;
      final haystack = '${route.method} ${route.pathTemplate} ${route.key}'
          .toLowerCase();
      return haystack.contains(_routeFilter.toLowerCase());
    }).toList();
  }

  List<ModelSpec> _filteredModels() {
    return _models.where((model) {
      if (_modelsOnlyOverrides && !_hasModelOverride(model.name)) {
        return false;
      }
      if (_modelFilter.trim().isEmpty) return true;
      final haystack = model.name.toLowerCase();
      return haystack.contains(_modelFilter.toLowerCase());
    }).toList();
  }

  bool _hasRouteOverride(String routeKey) {
    final rule = _routeRules[routeKey];
    return rule != null && rule.isNotEmpty;
  }

  bool _hasModelOverride(String modelName) {
    final override = _modelOverrides[modelName];
    return override != null && override.isNotEmpty;
  }

  List<Widget> _routesSectionSlivers() {
    final l10n = AppLocalizations.of(context)!;
    final filtered = _filteredRoutes();
    final slivers = <Widget>[
      _sectionSpacer(),
      _buildSectionHeader(
        headerKey: _routesHeaderKey,
        title: l10n.homeSectionRoutes,
        expanded: _routesExpanded,
        onToggle: () => setState(() => _routesExpanded = !_routesExpanded),
      ),
    ];
    if (!_routesExpanded) return slivers;
    if (_routes.isEmpty) {
      slivers.add(_buildEmptyListNotice(l10n.homeNoRoutes));
      return slivers;
    }
    slivers.add(_buildRoutesFilter());
    if (filtered.isEmpty) {
      slivers.add(_buildEmptyListNotice(l10n.homeNoMatches));
      return slivers;
    }
    slivers.add(_buildRoutesList(filtered));
    return slivers;
  }

  List<Widget> _modelsSectionSlivers() {
    final l10n = AppLocalizations.of(context)!;
    final filtered = _filteredModels();
    final slivers = <Widget>[
      _sectionSpacer(),
      _buildSectionHeader(
        headerKey: _modelsHeaderKey,
        title: l10n.homeSectionModels,
        expanded: _modelsExpanded,
        onToggle: () => setState(() => _modelsExpanded = !_modelsExpanded),
      ),
    ];
    if (!_modelsExpanded) return slivers;
    if (_models.isEmpty) {
      slivers.add(_buildEmptyListNotice(l10n.homeNoModels));
      return slivers;
    }
    slivers.add(_buildModelsFilter());
    if (filtered.isEmpty) {
      slivers.add(_buildEmptyListNotice(l10n.homeNoMatches));
      return slivers;
    }
    slivers.add(_buildModelsList(filtered));
    return slivers;
  }

  Widget _buildHeaderForm() {
    final l10n = AppLocalizations.of(context)!;
    if (_headerFields.isEmpty) {
      _headerFields.add(_HeaderField());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.homeRequestHeaders,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < _headerFields.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _headerFields[i].keyController,
                    decoration: InputDecoration(labelText: l10n.homeHeaderKey),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _headerFields[i].valueController,
                    decoration: InputDecoration(
                      labelText: l10n.homeHeaderValue,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => setState(() => _removeHeaderRow(i)),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(_addHeaderRow),
            icon: const Icon(Icons.add),
            label: Text(l10n.homeAddHeader),
          ),
        ),
      ],
    );
  }

  void _addHeaderRow() {
    _headerFields.add(_HeaderField());
  }

  void _removeHeaderRow(int index) {
    if (_headerFields.length <= 1) return;
    _headerFields[index].dispose();
    _headerFields.removeAt(index);
  }

  Widget _buildServerCard() {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _portController,
              decoration: InputDecoration(labelText: l10n.homePort),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              children: [
                ElevatedButton(
                  onPressed: _loading ? null : _startServer,
                  child: Text(l10n.homeStartServer),
                ),
                ElevatedButton(
                  onPressed: _loading ? null : _stopServer,
                  child: Text(l10n.homeStopServer),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Align(
                    alignment: .centerLeft,
                    child: Text(
                      _activeProject != null &&
                              _serverManager.isRunningFor(_activeProject!.id)
                          ? l10n.homeServerRunning
                          : l10n.homeServerStopped,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecCard() {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              children: [
                ChoiceChip(
                  label: Text(l10n.homeSpecFile),
                  selected: _specSource == SpecSource.file,
                  onSelected: (_) =>
                      setState(() => _specSource = SpecSource.file),
                ),
                ChoiceChip(
                  label: Text(l10n.homeSpecRaw),
                  selected: _specSource == SpecSource.raw,
                  onSelected: (_) =>
                      setState(() => _specSource = SpecSource.raw),
                ),
                ChoiceChip(
                  label: Text(l10n.homeSpecUrl),
                  selected: _specSource == SpecSource.url,
                  onSelected: (_) =>
                      setState(() => _specSource = SpecSource.url),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_specSource == SpecSource.file) ...[
              Row(
                children: [
                  Expanded(child: Text(_filePath ?? l10n.homeSpecNoFile)),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _loading ? null : _pickSpecFile,
                    child: Text(l10n.homeSpecChooseFile),
                  ),
                ],
              ),
            ],
            if (_specSource == SpecSource.raw) ...[
              TextField(
                controller: _rawSpecController,
                maxLines: 8,
                decoration: InputDecoration(
                  labelText: l10n.homeSpecOpenApiLabel,
                ),
              ),
            ],
            if (_specSource == SpecSource.url) ...[
              TextField(
                controller: _urlController,
                decoration: InputDecoration(labelText: l10n.homeSpecUrlLabel),
              ),
              const SizedBox(height: 8),
              _buildHeaderForm(),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              children: [
                ElevatedButton(
                  onPressed: _loading ? null : _loadSpec,
                  child: Text(l10n.homeSpecLoad),
                ),
                ElevatedButton(
                  onPressed: _loading ? null : _fetchRoutes,
                  child: Text(l10n.homeFetchRoutes),
                ),
                ElevatedButton(
                  onPressed: _loading ? null : _fetchState,
                  child: Text(l10n.homeFetchStatus),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.homeBaseUrl(_baseUrl)),
            const SizedBox(height: 8),
            if (_lastState != null) ...[
              Text(l10n.homeLastState),
              const SizedBox(height: 4),
              SelectableText(_lastState!, style: _mono(context)),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDtoSchemas(RouteSpec route) {
    if (route.responseSchemas.isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Text(AppLocalizations.of(context)!.homeResponseSchemasMissing),
      );
    }
    final entries = route.responseSchemas.entries.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in entries) _buildSchemaBlock(entry.key, entry.value),
      ],
    );
  }

  Widget _buildSchemaBlock(String statusCode, dynamic schema) {
    final schemaMap = schema is Map
        ? schema.map((key, value) => MapEntry(key.toString(), value))
        : const <String, dynamic>{};
    final schemaName = schemaMap['name']?.toString();
    final modelName = schemaName == null || schemaName.isEmpty
        ? AppLocalizations.of(context)!.homeStatusLabel(statusCode)
        : schemaName;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(modelName, style: const TextStyle(fontWeight: FontWeight.w600)),
          if (schemaName != null && schemaName.isNotEmpty)
            Text(
              AppLocalizations.of(context)!.homeStatusLabel(statusCode),
              style: const TextStyle(color: Colors.black54),
            ),
          const SizedBox(height: 4),
          _buildSchemaTree('root', schemaMap, 0),
        ],
      ),
    );
  }

  Widget _buildSchemaTree(String name, Map<String, dynamic> schema, int depth) {
    final type = (schema['type'] ?? 'object').toString();
    final format = schema['format']?.toString();
    final enumValues = schema['enum'] as List?;
    final nullable = schema['nullable'] as bool?;
    final required = schema['required'] as List?;
    final properties = schema['properties'] as Map?;
    final items = schema['items'];
    final oneOf = schema['oneOf'] as List?;
    final anyOf = schema['anyOf'] as List?;
    final allOf = schema['allOf'] as List?;
    final minLength = schema['minLength'];
    final maxLength = schema['maxLength'];
    final minimum = schema['minimum'];
    final maximum = schema['maximum'];
    final minItems = schema['minItems'];
    final maxItems = schema['maxItems'];
    final indent = 12.0 * depth;
    final typeLabel = format == null ? type : '$type ($format)';
    final enumLabel = enumValues == null
        ? ''
        : ' enum=[${enumValues.join(', ')}]';
    final requiredLabel = required == null
        ? ''
        : ' required=[${required.join(', ')}]';
    final nullableLabel = nullable == true ? ' nullable' : '';
    final constraints = <String>[
      if (minLength != null) 'minLength=$minLength',
      if (maxLength != null) 'maxLength=$maxLength',
      if (minimum != null) 'min=$minimum',
      if (maximum != null) 'max=$maximum',
      if (minItems != null) 'minItems=$minItems',
      if (maxItems != null) 'maxItems=$maxItems',
    ];
    final constraintLabel = constraints.isEmpty
        ? ''
        : ' ${constraints.join(' ')}';

    final children = <Widget>[
      Padding(
        padding: EdgeInsets.only(left: indent, bottom: 4),
        child: Text(
          '- $name: $typeLabel$nullableLabel$enumLabel$constraintLabel$requiredLabel',
          style: _mono(context),
        ),
      ),
    ];

    if (oneOf != null && oneOf.isNotEmpty) {
      children.add(_buildSchemaGroup('oneOf', oneOf, depth + 1));
    }
    if (anyOf != null && anyOf.isNotEmpty) {
      children.add(_buildSchemaGroup('anyOf', anyOf, depth + 1));
    }
    if (allOf != null && allOf.isNotEmpty) {
      children.add(_buildSchemaGroup('allOf', allOf, depth + 1));
    }

    if (type == 'object') {
      if (properties != null && properties.isNotEmpty) {
        properties.forEach((key, value) {
          if (value is Map) {
            children.add(
              _buildSchemaTree(
                key.toString(),
                value.cast<String, dynamic>(),
                depth + 1,
              ),
            );
          }
        });
      }
    } else if (type == 'array' && items is Map) {
      children.add(
        _buildSchemaTree('$name[]', items.cast<String, dynamic>(), depth + 1),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildSchemaGroup(String label, List items, int depth) {
    final indent = 12.0 * depth;
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label:'),
          const SizedBox(height: 2),
          for (var i = 0; i < items.length; i++)
            if (items[i] is Map)
              _buildSchemaTree(
                '$label[$i]',
                (items[i] as Map).cast<String, dynamic>(),
                depth + 1,
              ),
        ],
      ),
    );
  }

  Widget _buildRouteTile(RouteSpec route) {
    final l10n = AppLocalizations.of(context)!;
    final responses = route.responses.join(', ');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: ExpansionTile(
          title: Row(
            children: [
              Expanded(child: Text('${route.method} ${route.pathTemplate}')),
              Semantics(
                label: 'route_rules_button_${route.key}',
                button: true,
                excludeSemantics: true,
                child: TextButton(
                  key: ValueKey('route_rules_button_${route.key}'),
                  onPressed: () => _openRouteRulesEditor(route),
                  child: Text(l10n.homeEditRules),
                ),
              ),
            ],
          ),
          subtitle: Text(
            'key: ${route.key}  responses: [$responses]',
            style: _mono(context),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildDtoSchemas(route),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildModelTile(ModelSpec model) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: ExpansionTile(
          title: Row(
            children: [
              Expanded(child: Text(model.name)),
              Semantics(
                label: 'model_override_button_${model.name}',
                button: true,
                excludeSemantics: true,
                child: TextButton(
                  key: ValueKey('model_override_button_${model.name}'),
                  onPressed: () => _openModelOverrideEditor(model),
                  child: Text(l10n.homeSetDefaults),
                ),
              ),
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildSchemaTree('root', model.schema, 0),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _HeaderField {
  _HeaderField()
    : keyController = TextEditingController(),
      valueController = TextEditingController();

  final TextEditingController keyController;
  final TextEditingController valueController;

  void dispose() {
    keyController.dispose();
    valueController.dispose();
  }
}
