import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'admin_shell.dart';
import 'admin_store.dart';
import 'firebase_options.dart';
import 'pages/login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const AdminApp(home: AdminGate()));
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CargoLink Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: home,
    );
  }
}

/// Signed out → login page. Signed in as admin → dashboard. Anyone else is signed out again.
class AdminGate extends StatelessWidget {
  const AdminGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthRepository.instance.authStateChanges(),
      builder: (context, authSnap) {
        if (authSnap.connectionState == ConnectionState.waiting) return const _Loading();
        final user = authSnap.data;
        if (user == null) return const LoginPage();
        return StreamBuilder<AppUser?>(
          key: ValueKey(user.uid),
          stream: UserRepository.instance.watch(user.uid),
          builder: (context, snap) {
            if (snap.hasError) {
              return LoginPage(message: AuthRepository.friendlyError(snap.error!), signOutFirst: true);
            }
            if (!snap.hasData && snap.connectionState == ConnectionState.waiting) return const _Loading();
            final me = snap.data;
            if (me == null || me.role != UserRole.admin) {
              return const LoginPage(message: 'This account is not an admin.', signOutFirst: true);
            }
            return _AdminHome(me: me);
          },
        );
      },
    );
  }
}

/// Owns the live [AdminStore] for as long as the admin is logged in.
class _AdminHome extends StatefulWidget {
  const _AdminHome({required this.me});

  final AppUser me;

  @override
  State<_AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<_AdminHome> {
  final store = AdminStore();

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AdminShell(store: store, me: widget.me);
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(backgroundColor: AppColors.navy, body: Center(child: LogoTile(size: 80)));
}
