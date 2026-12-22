import 'dart:io';

class Logger {
  void info(String message) => stdout.writeln(message);
  void error(String message) => stderr.writeln(message);
}
