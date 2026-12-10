import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import 'auth_scaffold.dart';
import 'role_fields.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _plate = TextEditingController();
  UserRole _role = UserRole.customer;
  VehicleType _vehicle = VehicleType.loaderRickshaw;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password, _plate]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await AuthRepository.instance.signUp(
        email: _email.text,
        password: _password.text,
        name: _name.text,
        phone: _phone.text,
        role: _role,
        vehicleType: _vehicle,
        vehiclePlate: _plate.text,
      );
      // Back to the root, where the AuthGate now shows the right home screen.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) showMessage(context, AuthRepository.friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      header: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: Column(children: [
          Row(children: [
            IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back, color: Colors.white),
            ),
            const Spacer(),
          ]),
          const LogoTile(size: 52),
          const SizedBox(height: 10),
          const Text('AI-Powered Cargo Delivery', style: TextStyle(color: Color(0xFFC9D1DE), fontSize: 15)),
        ]),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Create Account', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            const Text('Safe and fairly priced deliveries.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
            const SizedBox(height: 16),
            RoleFields(
              role: _role,
              onRoleChanged: (r) => setState(() => _role = r),
              vehicleType: _vehicle,
              onVehicleChanged: (v) => setState(() => _vehicle = v),
              plateController: _plate,
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Full Name',
              hint: 'Ayesha Shahid',
              controller: _name,
              validator: (v) => (v == null || v.trim().length < 3) ? 'Enter your full name' : null,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Phone Number',
              hint: '03XX XXXXXXX',
              controller: _phone,
              keyboardType: TextInputType.phone,
              validator: validatePakPhone,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Email',
              hint: 'name@email.com',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              validator: (v) =>
                  RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : 'Enter a valid email',
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Password',
              hint: 'At least 6 characters',
              controller: _password,
              obscure: true,
              validator: (v) => (v == null || v.length < 6) ? 'At least 6 characters' : null,
            ),
            const SizedBox(height: 22),
            PrimaryButton(label: 'Create account', loading: _busy, onPressed: _create),
          ],
        ),
      ),
    );
  }
}
