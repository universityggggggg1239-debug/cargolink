import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

/// Admin login: navy background, white card in the mockup style.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.message, this.signOutFirst = false});

  /// Shown under the title, e.g. "This account is not an admin."
  final String? message;

  /// Sign out the current (non-admin) user when this page opens.
  final bool signOutFirst;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  /// Survives the sign-out below, which rebuilds the gate with a fresh LoginPage.
  static String? _flash;

  @override
  void initState() {
    super.initState();
    _error = widget.message ?? _flash;
    _flash = null;
    if (widget.signOutFirst) {
      _flash = widget.message;
      WidgetsBinding.instance.addPostFrameCallback((_) => AuthRepository.instance.signOut());
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AuthRepository.instance.signIn(_email.text, _password.text);
    } catch (e) {
      if (mounted) setState(() => _error = AuthRepository.friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.navy,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const LogoTile(size: 72),
            const SizedBox(height: 14),
            const CargoLinkWordmark(fontSize: 28),
            const SizedBox(height: 4),
            const Text('Admin Dashboard', style: TextStyle(color: Color(0xFFC9D1DE), fontSize: 16)),
            const SizedBox(height: 24),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: SectionCard(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Welcome Back', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    const Text('Log in with your admin account.', style: TextStyle(color: AppColors.textSecondary)),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: const TextStyle(color: AppColors.dangerText)),
                    ],
                    const SizedBox(height: 18),
                    AppTextField(
                      label: 'Email',
                      hint: 'admin@email.com',
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) => (v == null || !v.contains('@')) ? 'Enter your email' : null,
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Password',
                      controller: _password,
                      obscure: true,
                      validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                    ),
                    const SizedBox(height: 20),
                    PrimaryButton(label: 'Log in', loading: _busy, onPressed: _login),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
