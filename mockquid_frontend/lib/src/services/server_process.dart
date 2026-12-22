import 'dart:convert';
import 'dart:io';

class ServerProcess {
  Process? _process;

  bool get isRunning => _process != null;

  Future<Process> startExecutable({
    required String executablePath,
    required String port,
    String? workingDirectory,
    required void Function(String) onStdout,
    required void Function(String) onStderr,
    required void Function(int) onExit,
  }) async {
    final process = await Process.start(
      executablePath,
      const [],
      workingDirectory: workingDirectory,
      environment: {'PORT': port},
    );
    _process = process;
    process.stdout.transform(utf8.decoder).listen(onStdout);
    process.stderr.transform(utf8.decoder).listen(onStderr);
    process.exitCode.then(onExit);
    return process;
  }

  Future<Process> startDart({
    required String workingDirectory,
    required String port,
    required void Function(String) onStdout,
    required void Function(String) onStderr,
    required void Function(int) onExit,
  }) async {
    return startExecutable(
      executablePath: 'dart',
      workingDirectory: workingDirectory,
      port: port,
      onStdout: onStdout,
      onStderr: onStderr,
      onExit: onExit,
    );
  }

  void stop() {
    _process?.kill();
    _process = null;
  }
}
