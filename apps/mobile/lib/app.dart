import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';

import 'auth_gate.dart';

class CargoLinkApp extends StatelessWidget {
  const CargoLinkApp({super.key, this.home});

  /// Only set in widget tests; the real app starts at the [AuthGate].
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CargoLink',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: home ?? const AuthGate(),
    );
  }
}

/// Shows a short message at the bottom of the screen.
void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
