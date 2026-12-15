import 'enums.dart';

/// Stored in Firestore `users/{uid}`.
class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.language = ChatLanguage.english,
    this.verified = false,
    this.isOnline = false,
    this.vehicleType,
    this.vehiclePlate,
    this.cnicUrl,
    this.licenceUrl,
  });

  final String uid;
  final String name;
  final String email;
  final String phone;
  final UserRole role;
  final ChatLanguage language;

  /// Drivers and helpers must be verified by the admin before they get jobs.
  final bool verified;
  final bool isOnline;

  /// Drivers only.
  final VehicleType? vehicleType;
  final String? vehiclePlate;

  /// Photo of the CNIC (drivers and helpers), checked by the admin before verifying.
  final String? cnicUrl;

  /// Photo of the driving licence (drivers only).
  final String? licenceUrl;

  /// Every document the admin needs to see has been uploaded.
  bool get hasDocuments => cnicUrl != null && (role != UserRole.driver || licenceUrl != null);

  bool get isStaff => role == UserRole.driver || role == UserRole.helper;

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'phone': phone,
        'role': role.name,
        'language': language.code,
        'verified': verified,
        'isOnline': isOnline,
        'vehicleType': vehicleType?.name,
        'vehiclePlate': vehiclePlate,
        'cnicUrl': cnicUrl,
        'licenceUrl': licenceUrl,
      };

  factory AppUser.fromMap(String uid, Map<String, dynamic> m) => AppUser(
        uid: uid,
        name: (m['name'] ?? '') as String,
        email: (m['email'] ?? '') as String,
        phone: (m['phone'] ?? '') as String,
        role: enumByName(UserRole.values, m['role'] as String?, UserRole.customer),
        language: ChatLanguage.fromCode(m['language'] as String?),
        verified: (m['verified'] ?? false) as bool,
        isOnline: (m['isOnline'] ?? false) as bool,
        vehicleType: m['vehicleType'] == null
            ? null
            : enumByName(VehicleType.values, m['vehicleType'] as String?, VehicleType.loaderRickshaw),
        vehiclePlate: m['vehiclePlate'] as String?,
        cnicUrl: m['cnicUrl'] as String?,
        licenceUrl: m['licenceUrl'] as String?,
      );
}
