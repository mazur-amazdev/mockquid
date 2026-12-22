import 'dart:io';

import 'package:flutter/material.dart';

import 'src/app.dart';
import 'src/services/server_manager.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ProcessSignal.sigint.watch().listen((_) {
    ServerManager.instance.stopAll();
  });
  ProcessSignal.sigterm.watch().listen((_) {
    ServerManager.instance.stopAll();
  });
  runApp(const MockquidApp());
}
