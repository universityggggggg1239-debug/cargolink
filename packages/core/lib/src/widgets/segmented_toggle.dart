import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Two or more pill buttons side by side; the selected one is navy ("Intra-city | Inter-city").
class SegmentedToggle extends StatelessWidget {
  const SegmentedToggle({super.key, required this.options, required this.selectedIndex, required this.onChanged});

  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Material(
              color: i == selectedIndex ? AppColors.navy : AppColors.inputFill,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => onChanged(i),
                child: SizedBox(
                  height: 44,
                  child: Center(
                    child: Text(
                      options[i],
                      style: TextStyle(
                        color: i == selectedIndex ? Colors.white : AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
