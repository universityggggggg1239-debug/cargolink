import 'package:cargolink_core/cargolink_core.dart';
import 'package:cargolink_data/cargolink_data.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../app.dart';
import 'role_fields.dart';

/// Shown once to users who signed in with Google and have no profile yet.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key, required this.user});

  final User user;

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.displayName ?? '');
  final _phone = TextEditingController();
  final _plate = TextEditingController();
  UserRole _role = UserRole.customer;
  VehicleType _vehicle = VehicleType.loaderRickshaw;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _plate.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await UserRepository.instance.createProfile(AppUser(
        uid: widget.user.uid,
        name: _name.text.trim(),
        email: widget.user.email ?? '',
        phone: _phone.text.trim(),
        role: _role,
        vehicleType: _role == UserRole.driver ? _vehicle : null,
        vehiclePlate: _role == UserRole.driver ? _plate.text.trim().toUpperCase() : null,
      ));
    } catch (e) {
      if (mounted) showMessage(context, AuthRepository.friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete your profile'),
        actions: [TextButton(onPressed: AuthRepository.instance.signOut, child: const Text('Log out'))],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SectionCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
              ]),
            ),
            const SizedBox(height: 16),
            PrimaryButton(label: 'Continue', loading: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
