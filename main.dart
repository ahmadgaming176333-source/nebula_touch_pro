import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/app_repository.dart';
import 'data/shared_prefs_adapter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = AppRepository(SharedPrefsStorageAdapter());
  // The app shows a spinner until this completes.
  unawaited(repository.load());
  runApp(NebulaApp(repository: repository));
}
