import 'package:cargolink_core/cargolink_core.dart';
import 'package:flutter/material.dart';

/// "I am a: Customer | Driver / Helper", plus Driver | Helper and the vehicle
/// fields for drivers. Used on Sign-up and Complete-profile.
class RoleFields extends StatelessWidget {
  const RoleFields({
    super.key,
    required this.role,
    required this.onRoleChanged,
    required this.vehicleType,
    required this.onVehicleChanged,
    required this.plateController,
  });

  final UserRole role;
  final ValueChanged<UserRole> onRoleChanged;
  final VehicleType vehicleType;
  final ValueChanged<VehicleType> onVehicleChanged;
  final TextEditingController plateController;

  @override
  Widget build(BuildContext context) {
    final staff = role != UserRole.customer;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('I am a', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: RoleToggleCard(
            icon: Icons.person_outline,
            label: 'Customer',
            selected: !staff,
            onTap: () => onRoleChanged(UserRole.customer),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RoleToggleCard(
            icon: Icons.local_shipping_outlined,
            label: 'Driver / Helper',
            selected: staff,
            onTap: () => onRoleChanged(UserRole.driver),
          ),
        ),
      ]),
      if (staff) ...[
        const SizedBox(height: 12),
        SegmentedToggle(
          options: const ['Driver', 'Helper'],
          selectedIndex: role == UserRole.helper ? 1 : 0,
          onChanged: (i) => onRoleChanged(i == 0 ? UserRole.driver : UserRole.helper),
        ),
      ],
      if (role == UserRole.driver) ...[
        const SizedBox(height: 14),
        const Text('Vehicle', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
        const SizedBox(height: 8),
        DropdownButtonFormField<VehicleType>(
          initialValue: vehicleType,
          items: [
            for (final v in VehicleType.values) DropdownMenuItem(value: v, child: Text(v.label)),
          ],
          onChanged: (v) {
            if (v != null) onVehicleChanged(v);
          },
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Number plate',
          hint: 'LEA-1234',
          controller: plateController,
          validator: (v) => (v == null || v.trim().length < 3) ? 'Enter the number plate' : null,
        ),
      ],
      if (staff)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            'After sign-up you upload a photo of your CNIC'
            '${role == UserRole.driver ? ' and driving licence' : ''}. '
            'The admin checks it and verifies you before you get jobs.',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
        ),
    ]);
  }
}

String? validatePakPhone(String? v) {
  final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
  return RegExp(r'^03\d{9}$').hasMatch(digits) ? null : 'Use the format 03XX XXXXXXX';
}
