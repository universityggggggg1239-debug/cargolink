import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'screens/auth/complete_profile_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/pending_verification_screen.dart';
import 'screens/customer/customer_home_screen.dart';
import 'screens/driver/driver_home_screen.dart';

/// Picks the first screen from the login state and the user's role.
/// Logging in or out anywhere in the app makes this switch screens by itself.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthRepository.instance;
    return StreamBuilder<User?>(
      stream: auth.authStateChanges(),
      builder: (context, authSnap) {
        if (authSnap.connectionState == ConnectionState.waiting) return const _Loading();
        final user = authSnap.data;
        if (user == null) return const LoginScreen();

        return ValueListenableBuilder<bool>(
          valueListenable: auth.creatingProfile,
          builder: (context, creating, _) {
            if (creating) return const _Loading();
            return StreamBuilder<AppUser?>(
              key: ValueKey(user.uid),
              stream: UserRepository.instance.watch(user.uid),
              builder: (context, snap) {
                if (snap.hasError) return _ErrorScreen(error: snap.error!);
                if (!snap.hasData && snap.connectionState == ConnectionState.waiting) return const _Loading();
                final me = snap.data;
                if (me == null) return CompleteProfileScreen(user: user);
                switch (me.role) {
                  case UserRole.customer:
                    return CustomerHomeScreen(me: me);
                  case UserRole.driver:
                  case UserRole.helper:
                    return me.verified ? DriverHomeScreen(me: me) : PendingVerificationScreen(me: me);
                  case UserRole.admin:
                    return const _AdminNotice();
                }
              },
            );
          },
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: AppColors.navy,
        body: Center(child: LogoTile(size: 80)),
      );
}

class _ErrorScreen extends StatelessWidget {
  const _ErrorScreen({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(AuthRepository.friendlyError(error), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              PrimaryButton(label: 'Log out', onPressed: AuthRepository.instance.signOut),
            ]),
          ),
        ),
      );
}

class _AdminNotice extends StatelessWidget {
  const _AdminNotice();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('This is an admin account.\nPlease use the CargoLink admin website.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 16)),
              const SizedBox(height: 16),
              PrimaryButton(label: 'Log out', onPressed: AuthRepository.instance.signOut),
            ]),
          ),
        ),
      );
}
