import 'package:flutter/widgets.dart';

import '../models/campus.dart';
import 'main_shell.dart';
import 'staff/staff_shell.dart';

/// First screen after login for each role.
Widget homeForRole(UserRole role) => switch (role) {
  UserRole.student => const MainShell(),
  UserRole.officer => const StaffShell(role: UserRole.officer),
  UserRole.admin => const StaffShell(role: UserRole.admin),
};
