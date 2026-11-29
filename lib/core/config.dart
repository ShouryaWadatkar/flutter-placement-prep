import '../models/campus.dart';

/// Access codes for staff sign-up in device-only mode (no Firebase), where
/// there is no admin to approve new staff. They only unlock roles on that one
/// device. With Firebase, staff sign-ups are approved by an admin instead and
/// these codes are not used.
class AccessCodes {
  static const officer = 'TPO-2026';
  static const admin = 'ADMIN-2026';

  static String? forRole(UserRole role) => switch (role) {
    UserRole.student => null,
    UserRole.officer => officer,
    UserRole.admin => admin,
  };
}
