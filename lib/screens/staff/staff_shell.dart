import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/theme.dart';
import '../../models/campus.dart';
import 'admin_overview_screen.dart';
import 'drives_screen.dart';
import 'manage_users_screen.dart';
import 'notices_screen.dart';
import 'officer_dashboard_screen.dart';
import 'placement_hub_screen.dart';
import 'question_bank_screen.dart';
import 'reports_screen.dart';
import 'students_screen.dart';

/// Bottom-tab home for placement officers and admins.
class StaffShell extends StatefulWidget {
  final UserRole role;
  const StaffShell({super.key, required this.role});

  @override
  State<StaffShell> createState() => _StaffShellState();
}

class _StaffShellState extends State<StaffShell> {
  int _index = 0;

  late final List<(IconData, IconData, String, Widget)> _tabs =
      widget.role == UserRole.admin
      ? const [
          (
            Icons.space_dashboard_rounded,
            Icons.space_dashboard_outlined,
            'Overview',
            AdminOverviewScreen(),
          ),
          (
            Icons.group_rounded,
            Icons.group_outlined,
            'Users',
            ManageUsersScreen(),
          ),
          (
            Icons.quiz_rounded,
            Icons.quiz_outlined,
            'Questions',
            QuestionBankScreen(),
          ),
          (
            Icons.work_rounded,
            Icons.work_outline_rounded,
            'Placement',
            PlacementHubScreen(),
          ),
          (
            Icons.insights_rounded,
            Icons.insights_outlined,
            'Reports',
            ReportsScreen(),
          ),
        ]
      : const [
          (
            Icons.home_rounded,
            Icons.home_outlined,
            'Dashboard',
            OfficerDashboardScreen(),
          ),
          (
            Icons.groups_rounded,
            Icons.groups_outlined,
            'Students',
            StudentsScreen(),
          ),
          (
            Icons.work_rounded,
            Icons.work_outline_rounded,
            'Drives',
            DrivesScreen(),
          ),
          (
            Icons.campaign_rounded,
            Icons.campaign_outlined,
            'Notices',
            NoticesScreen(),
          ),
          (
            Icons.insights_rounded,
            Icons.insights_outlined,
            'Reports',
            ReportsScreen(),
          ),
        ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [for (final t in _tabs) t.$4],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (i != _index) HapticFeedback.selectionClick();
                        setState(() => _index = i);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Icon(
                              i == _index ? _tabs[i].$1 : _tabs[i].$2,
                              key: ValueKey(i == _index),
                              color: i == _index
                                  ? AppColors.primary
                                  : AppColors.textMuted,
                              size: 24,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _tabs[i].$3,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: i == _index
                                  ? AppColors.primary
                                  : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
