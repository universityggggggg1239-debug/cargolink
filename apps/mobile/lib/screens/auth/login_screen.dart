import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import 'auth_scaffold.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _remember = true;
  bool _busy = false;
  ChatLanguage _language = ChatLanguage.english;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      // On success the AuthGate switches to the right home screen.
    } catch (e) {
      if (mounted) showMessage(context, AuthRepository.friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _login() {
    if (!_formKey.currentState!.validate()) return;
    _run(() => AuthRepository.instance.signIn(_email.text, _password.text));
  }

  Future<void> _forgot() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      showMessage(context, 'Type your email above first, then tap Forgot?');
      return;
    }
    await _run(() async {
      await AuthRepository.instance.sendPasswordReset(email);
      if (mounted) showMessage(context, 'Password reset link sent to $email');
    });
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: LanguagePill(language: _language, onChanged: (l) => setState(() => _language = l)),
            ),
            const SizedBox(height: 4),
            const LogoTile(size: 76),
            const SizedBox(height: 14),
            const CargoLinkWordmark(fontSize: 26),
            const SizedBox(height: 4),
            const Text('AI-Powered Cargo Delivery', style: TextStyle(color: Color(0xFFC9D1DE), fontSize: 15)),
          ],
        ),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Welcome Back', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            const Text('Log in to book and track your cargo.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
            const SizedBox(height: 20),
            AppTextField(
              label: 'Email',
              hint: 'name@email.com',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              validator: (v) => (v == null || !v.contains('@')) ? 'Enter your email' : null,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Password',
              hint: '••••••••',
              controller: _password,
              obscure: true,
              validator: (v) => (v == null || v.length < 6) ? 'At least 6 characters' : null,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                GestureDetector(
                  onTap: () => setState(() => _remember = !_remember),
                  child: Row(children: [
                    Icon(_remember ? Icons.check_box : Icons.check_box_outline_blank,
                        size: 20, color: _remember ? AppColors.orange : AppColors.hint),
                    const SizedBox(width: 6),
                    const Text('Remember me', style: TextStyle(color: AppColors.textSecondary)),
                  ]),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _busy ? null : _forgot,
                  child: const Text('Forgot?', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            PrimaryButton(label: 'Log in', loading: _busy, onPressed: _login),
            const SizedBox(height: 18),
            const Center(child: Text('or continue with', style: TextStyle(color: AppColors.textSecondary))),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : () => _run(AuthRepository.instance.signInWithGoogle),
                  child: const Text('Google'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => showMessage(context, 'Phone OTP login is coming soon. Use email or Google.'),
                  child: const Text('Phone OTP'),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Text('No account? ', style: TextStyle(color: AppColors.textSecondary)),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignupScreen())),
                  child: const Text('Sign Up',
                      style: TextStyle(color: AppColors.orange, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
