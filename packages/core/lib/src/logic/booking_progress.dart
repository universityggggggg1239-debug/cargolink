import '../models/booking.dart';
import '../models/enums.dart';

enum ProgressState { done, current, upcoming }

/// One row of a booking's status timeline.
class ProgressStep {
  const ProgressStep(this.label, this.state, [this.time]);

  final String label;
  final ProgressState state;

  /// When the step happened, if known.
  final DateTime? time;
}

/// Turns a booking into the ordered steps shown on the customer, driver and admin screens:
/// Requested → Approved → Assigned → Picked up → In transit → Delivered.
///
/// A rejected or cancelled booking ends at the step where it stopped, followed by a final
/// "Rejected" / "Cancelled" step.
class BookingProgress {
  BookingProgress._();

  static const _flow = [
    BookingStatus.pending,
    BookingStatus.approved,
    BookingStatus.assigned,
    BookingStatus.pickedUp,
    BookingStatus.inTransit,
    BookingStatus.delivered,
  ];

  static String _label(BookingStatus s) => s == BookingStatus.pending ? 'Requested' : s.label;

  static DateTime? _time(Booking b, BookingStatus s) => switch (s) {
        BookingStatus.pending => b.createdAt,
        BookingStatus.approved => b.approvedAt,
        BookingStatus.assigned => b.assignedAt,
        BookingStatus.pickedUp => b.pickupScannedAt,
        BookingStatus.inTransit => null,
        BookingStatus.delivered => b.deliveryScannedAt,
        BookingStatus.cancelled => b.cancelledAt,
        BookingStatus.rejected => null,
      };

  /// 0-based position of [s] in the normal flow, or -1 for rejected / cancelled.
  static int indexOf(BookingStatus s) => _flow.indexOf(s);

  /// Share of the normal flow completed (0–1). Rejected and cancelled count as 0.
  static double fraction(BookingStatus s) {
    final i = indexOf(s);
    return i < 0 ? 0 : i / (_flow.length - 1);
  }

  static List<ProgressStep> steps(Booking b) {
    final stopped = b.status == BookingStatus.rejected || b.status == BookingStatus.cancelled;
    if (stopped) {
      // Work out how far it got before stopping.
      final reached = b.assignedAt != null
          ? 2
          : b.approvedAt != null
              ? 1
              : 0;
      return [
        for (var i = 0; i <= reached; i++) ProgressStep(_label(_flow[i]), ProgressState.done, _time(b, _flow[i])),
        ProgressStep(b.status.label, ProgressState.current, _time(b, b.status)),
      ];
    }

    final current = indexOf(b.status);
    return [
      for (var i = 0; i < _flow.length; i++)
        ProgressStep(
          _label(_flow[i]),
          i < current || b.status == BookingStatus.delivered
              ? ProgressState.done
              : i == current
                  ? ProgressState.current
                  : ProgressState.upcoming,
          i <= current ? _time(b, _flow[i]) : null,
        ),
    ];
  }
}
