/// Shared code for the CargoLink mobile app and admin dashboard.
library cargolink_core;

// Theme
export 'src/theme/app_colors.dart';
export 'src/theme/app_theme.dart';

// Models
export 'src/models/enums.dart';
export 'src/models/cargo_item.dart';
export 'src/models/pricing_config.dart';
export 'src/models/booking.dart';
export 'src/models/app_user.dart';
export 'src/models/driver_location.dart';
export 'src/models/saver_group.dart';
export 'src/models/chat_message.dart';

// Business rules (pure Dart, unit-tested)
export 'src/logic/helper_rules.dart';
export 'src/logic/vehicle_selector.dart';
export 'src/logic/pricing_engine.dart';
export 'src/logic/qr_payload.dart';
export 'src/logic/qr_check.dart';
export 'src/logic/geo.dart';
export 'src/logic/saver_planner.dart';
export 'src/logic/format.dart';
export 'src/logic/booking_progress.dart';
export 'src/logic/ar_measure.dart';

// Demo data (until Firestore is connected)
export 'src/demo/demo_data.dart';

// Widgets
export 'src/widgets/cargo_logo.dart';
export 'src/widgets/primary_button.dart';
export 'src/widgets/app_text_field.dart';
export 'src/widgets/section_card.dart';
export 'src/widgets/status_chip.dart';
export 'src/widgets/role_toggle_card.dart';
export 'src/widgets/mode_option_tile.dart';
export 'src/widgets/segmented_toggle.dart';
export 'src/widgets/price_card.dart';
export 'src/widgets/status_timeline.dart';
