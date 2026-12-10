import 'package:flutter/material.dart';

import '../logic/booking_progress.dart';
import '../models/booking.dart';
import '../models/enums.dart';
import '../theme/app_colors.dart';

/// Vertical stepper: Requested → Approved → Assigned → Picked up → In transit → Delivered.
/// Used on the customer booking screen, the driver job screen and the admin booking drawer.
class StatusTimeline extends StatelessWidget {
  const StatusTimeline({super.key, required this.booking});

  final Booking booking;

  static String _time(DateTime t) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    return '${t.day} ${months[t.month - 1]}, $h:$m ${t.hour < 12 ? 'am' : 'pm'}';
  }

  @override
  Widget build(BuildContext context) {
    final steps = BookingProgress.steps(booking);
    final stopped = booking.status == BookingStatus.rejected || booking.status == BookingStatus.cancelled;

    return Column(children: [
      for (var i = 0; i < steps.length; i++)
        _Row(
          step: steps[i],
          isLast: i == steps.length - 1,
          stoppedHere: stopped && i == steps.length - 1,
          timeText: steps[i].time == null ? null : _time(steps[i].time!),
        ),
    ]);
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.step, required this.isLast, required this.stoppedHere, this.timeText});

  final ProgressStep step;
  final bool isLast;
  final bool stoppedHere;
  final String? timeText;

  @override
  Widget build(BuildContext context) {
    final Color dot;
    final IconData? icon;
    if (stoppedHere) {
      dot = AppColors.dangerText;
      icon = Icons.close;
    } else if (step.state == ProgressState.done) {
      dot = AppColors.successText;
      icon = Icons.check;
    } else if (step.state == ProgressState.current) {
      dot = AppColors.orange;
      icon = null;
    } else {
      dot = AppColors.border;
      icon = null;
    }
    final upcoming = step.state == ProgressState.upcoming;

    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 24,
          child: Column(children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: upcoming ? AppColors.surface : dot,
                shape: BoxShape.circle,
                border: Border.all(color: dot, width: 2),
              ),
              child: icon == null
                  ? (step.state == ProgressState.current
                      ? const Center(child: CircleAvatar(radius: 4, backgroundColor: Colors.white))
                      : null)
                  : Icon(icon, size: 14, color: Colors.white),
            ),
            if (!isLast)
              Expanded(
                child: Container(
                  width: 2,
                  margin: const EdgeInsets.symmetric(vertical: 2),
                  color: step.state == ProgressState.done ? AppColors.successText : AppColors.border,
                ),
              ),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(step.label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: step.state == ProgressState.current ? FontWeight.w700 : FontWeight.w500,
                    color: upcoming ? AppColors.hint : AppColors.textPrimary,
                  )),
              if (timeText != null)
                Text(timeText!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Thin horizontal progress bar for list cards (0–1 through the normal flow).
class StatusProgressBar extends StatelessWidget {
  const StatusProgressBar({super.key, required this.status});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: BookingProgress.fraction(status),
        minHeight: 6,
        backgroundColor: AppColors.inputFill,
        valueColor: AlwaysStoppedAnimation(
          status == BookingStatus.delivered ? AppColors.successText : AppColors.orange,
        ),
      ),
    );
  }
}
