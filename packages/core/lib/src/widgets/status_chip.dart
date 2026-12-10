import 'package:flutter/material.dart';

import '../models/enums.dart';

/// Pending (orange), Approved (green), Rejected (red) … pill.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(color: status.tint, borderRadius: BorderRadius.circular(12)),
      child: Text(
        status.label,
        style: TextStyle(color: status.textColor, fontWeight: FontWeight.w500, fontSize: 13),
      ),
    );
  }
}
