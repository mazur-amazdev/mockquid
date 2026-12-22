import 'dart:convert';
import 'dart:io';

import 'embedded_server.dart';
import 'server_process.dart';
import 'package:path_provider/path_provider.dart';

class RunningProcessInfo {
  const RunningProcessInfo({
    required this.projectId,
    required this.pid,
    required this.port,
  });

  final String projectId;
  final int pid;
  final String port;

  factory RunningProcessInfo.fromJson(Map<String, dynamic> json) {
    return RunningProcessInfo(
      projectId: json['projectId']?.toString() ?? 'unknown',
      pid: (json['pid'] as num?)?.toInt() ?? -1,
      port: json['port']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {'projectId': projectId, 'pid': pid, 'port': port};
  }
}

class TerminationResult {
  const TerminationResult({required this.killed, required this.failed});

  final int killed;
  final int failed;
}

class ServerManager {
  ServerManager._();

  static final ServerManager instance = ServerManager._();

  final Map<String, ServerProcess> _processes = {};
  final Map<String, String> _portsByProject = {};
  final Map<String, int> _pidsByProject = {};
  List<RunningProcessInfo> _staleEntries = [];

  bool get isRunning => _processes.isNotEmpty;

  List<String> get runningProjectIds =>
      List.unmodifiable(_processes.keys.toList()..sort());

  bool isRunningFor(String projectId) => _processes.containsKey(projectId);

  String? portFor(String projectId) => _portsByProject[projectId];

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}${Platform.pathSeparator}mockquid_running.json');
  }

  Future<List<RunningProcessInfo>> loadPersisted() async {
    final file = await _file();
    if (!await file.exists()) {
      _staleEntries = [];
      return [];
    }
    final raw = await file.readAsString();
    if (raw.isEmpty) {
      _staleEntries = [];
      return [];
    }
    final data = jsonDecode(raw);
    if (data is! List) {
      _staleEntries = [];
      return [];
    }
    _staleEntries = data
        .whereType<Map>()
        .map((e) => RunningProcessInfo.fromJson(e.cast<String, dynamic>()))
        .where((e) => e.pid > 0)
        .toList();
    return List<RunningProcessInfo>.from(_staleEntries);
  }

  Future<void> clearPersisted() async {
    _staleEntries = [];
    await _persist();
  }

  Future<TerminationResult> terminatePersisted(
    List<RunningProcessInfo> entries,
  ) async {
    var killed = 0;
    var failed = 0;
    for (final entry in entries) {
      if (await _isServerAlive(entry.pid)) {
        // On Windows this ends the process right away.
        Process.killPid(entry.pid);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      if (await _isServerAlive(entry.pid)) {
        Process.killPid(entry.pid, ProcessSignal.sigkill);
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      if (await _isServerAlive(entry.pid)) {
        failed += 1;
      } else {
        killed += 1;
        _staleEntries = _staleEntries.where((e) => e.pid != entry.pid).toList();
      }
    }
    await _persist();
    return TerminationResult(killed: killed, failed: failed);
  }

  Future<void> _persist() async {
    final file = await _file();
    await file.parent.create(recursive: true);
    final current = _pidsByProject.entries
        .map(
          (entry) => RunningProcessInfo(
            projectId: entry.key,
            pid: entry.value,
            port: _portsByProject[entry.key] ?? '',
          ),
        )
        .toList();
    final all = [
      ..._staleEntries.where(
        (e) =>
            !current.any((c) => c.pid == e.pid || c.projectId == e.projectId),
      ),
      ...current,
    ];
    await file.writeAsString(jsonEncode(all.map((e) => e.toJson()).toList()));
  }

  /// Whether [pid] is still a Mockquid server. Checks the process name as well,
  /// because the OS may have given the PID to another program since.
  Future<bool> _isServerAlive(int pid) async {
    final result = Platform.isWindows
        ? await Process.run('tasklist', ['/FI', 'PID eq $pid', '/NH'])
        : await Process.run('ps', ['-p', '$pid', '-o', 'comm=']);
    return result.exitCode == 0 &&
        result.stdout.toString().contains('mockquid_server');
  }

  Future<void> start({
    required String projectId,
    required String port,
    required void Function(String) onStdout,
    required void Function(String) onStderr,
    required void Function(int) onExit,
  }) async {
    final existingPort = _portsByProject.entries
        .firstWhere(
          (entry) => entry.value == port && entry.key != projectId,
          orElse: () => const MapEntry('', ''),
        )
        .key;
    if (existingPort.isNotEmpty) {
      throw StateError('Port $port is already used by another project.');
    }
    if (isRunningFor(projectId)) {
      final currentPort = _portsByProject[projectId];
      if (currentPort == port) {
        return;
      }
      stop(projectId);
    }
    final executable = await EmbeddedServer.extract();
    final process = ServerProcess();
    final running = await process.startExecutable(
      executablePath: executable,
      port: port,
      onStdout: (data) {
        for (final line in const LineSplitter().convert(data)) {
          onStdout(line);
        }
      },
      onStderr: (data) {
        for (final line in const LineSplitter().convert(data)) {
          onStderr(line);
        }
      },
      onExit: (code) {
        _processes.remove(projectId);
        _portsByProject.remove(projectId);
        _pidsByProject.remove(projectId);
        _persist();
        onExit(code);
      },
    );
    _processes[projectId] = process;
    _portsByProject[projectId] = port;
    _pidsByProject[projectId] = running.pid;
    await _persist();
  }

  void stop(String projectId) {
    _processes.remove(projectId)?.stop();
    _portsByProject.remove(projectId);
    _pidsByProject.remove(projectId);
    _persist();
  }

  void stopAll() {
    for (final process in _processes.values) {
      process.stop();
    }
    _processes.clear();
    _portsByProject.clear();
    _pidsByProject.clear();
    _persist();
  }
}
