import '../models/campus.dart';

/// Access codes needed to sign up as staff.
///
/// These live in the app, so they only keep casual users out: anyone who
/// reads the source can see them. Real protection needs a server that checks
/// roles (see README, "Limitations").
class AccessCodes {
  static const officer = 'TPO-2026';
  static const admin = 'ADMIN-2026';

  static String? forRole(UserRole role) => switch (role) {
    UserRole.student => null,
    UserRole.officer => officer,
    UserRole.admin => admin,
  };
}
