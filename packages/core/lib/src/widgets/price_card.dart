import 'package:flutter/material.dart';

import '../logic/format.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Navy "Estimated price  PKR 5,200" card.
class PriceCard extends StatelessWidget {
  const PriceCard({super.key, required this.amount, this.label = 'Estimated price', this.footnote});

  final String label;
  final double amount;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(AppTheme.cardRadius)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Color(0xFFB8C2D3), fontSize: 14)),
          const SizedBox(height: 4),
          Text(formatPkr(amount),
              style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
          if (footnote != null) ...[
            const SizedBox(height: 4),
            Text(footnote!, style: const TextStyle(color: Color(0xFFB8C2D3), fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
