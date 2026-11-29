import 'package:flutter/widgets.dart';

import '../models/campus.dart';
import '../state/app_state.dart';
import 'main_shell.dart';
import 'pending_approval_screen.dart';
import 'profile_setup_screen.dart';
import 'staff/staff_shell.dart';

/// First screen after login for each role.
Widget homeForRole(UserRole role) => switch (role) {
  UserRole.student => const MainShell(),
  UserRole.officer => const StaffShell(role: UserRole.officer),
  UserRole.admin => const StaffShell(role: UserRole.admin),
};

/// First screen for the signed-in user: waiting for staff approval, a new
/// student's profile setup, or their role's home.
Widget homeFor(AppState state) {
  final p = state.profile;
  if (p == null) return homeForRole(UserRole.student);
  if (p.awaitingApproval) return const PendingApprovalScreen();
  final newStudent =
      p.role == UserRole.student &&
      p.college.isEmpty &&
      p.branch.isEmpty &&
      state.attempts.isEmpty;
  if (newStudent) return const ProfileSetupScreen();
  return homeForRole(p.role);
}
