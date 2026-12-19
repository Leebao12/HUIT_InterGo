import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app/interngo_app.dart';
import 'core/config/build_environment.dart';
import 'features/diagnostics/diagnostic_screen.dart';

export 'app/interngo_app.dart' show MyApp;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!BuildEnvironment.isConfigured) {
    runApp(const MaterialApp(home: ConfigurationRequiredScreen()));
    return;
  }
  final options = BuildEnvironment.firebaseOptions;
  if (options != null) {
    try {
      await Firebase.initializeApp(options: options);
    } catch (_) {
      runApp(
        ProviderScope(
          overrides: [
            firebaseInitializationFailedProvider.overrideWithValue(true),
          ],
          child: const MyApp(),
        ),
      );
      return;
    }
  }
  runApp(const ProviderScope(child: MyApp()));
}
