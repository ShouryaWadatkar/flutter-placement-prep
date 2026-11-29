import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/question_bank.dart';
import '../../models/campus.dart';
import '../../state/app_state.dart';
import '../../state/campus_store.dart';
import 'staff_widgets.dart';

/// Admin home: totals for users, activity, drives and the question bank.
class AdminOverviewScreen extends StatelessWidget {
  const AdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final campus = context.watch<CampusStore>();
    final name = context.watch<AppState>().profile?.firstName ?? 'Admin';
    final users = campus.users;
    int countOf(UserRole r) => users.where((u) => u.role == r).length;
    final deactivated = users.where((u) => !u.active).length;
    final quizzes = users.fold<int>(0, (s, u) => s + u.quizzes);
    final onDevice = users.where((u) => !u.demo).toList();

    return StaffPage(
      title: 'Hi, $name',
      subtitle: 'Admin · everything at a glance',
      children: [
        StatGrid(
          tiles: [
            StatTile(
              label: 'Students',
              value: '${countOf(UserRole.student)}',
              icon: Icons.school_outlined,
            ),
            StatTile(
              label: 'Placement officers',
              value: '${countOf(UserRole.officer)}',
              icon: Icons.badge_outlined,
            ),
            StatTile(
              label: 'Admins',
              value: '${countOf(UserRole.admin)}',
              icon: Icons.admin_panel_settings_outlined,
            ),
            StatTile(
              label: 'Deactivated',
              value: '$deactivated',
              icon: Icons.block_rounded,
            ),
            StatTile(
              label: 'Quizzes taken',
              value: '$quizzes',
              icon: Icons.quiz_outlined,
            ),
            StatTile(
              label: 'Open drives',
              value: '${campus.drives.where((d) => d.isOpen).length}',
              icon: Icons.work_outline_rounded,
            ),
          ],
        ),
        const SectionTitle('Question bank'),
        FutureBuilder(
          future: Future.wait([
            QuestionBank.instance.allAptitude(),
            QuestionBank.instance.allCoding(),
          ]),
          builder: (context, snap) {
            final apt = snap.hasData ? (snap.data![0] as List).length : null;
            final code = snap.hasData ? (snap.data![1] as List).length : null;
            return StaffCard(
              child: Row(
                children: [
                  Expanded(
                    child: _Count(label: 'Aptitude', value: apt),
                  ),
                  Container(width: 1, height: 36, color: AppColors.border),
                  Expanded(
                    child: _Count(label: 'Coding', value: code),
                  ),
                ],
              ),
            );
          },
        ),
        SectionTitle('Accounts on this phone', action: '${onDevice.length}'),
        StaffCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: [
              for (final u in onDevice)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      InitialsAvatar(u.name),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u.name,
                              style: GoogleFonts.inter(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              u.email,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      RoleChip(u.role),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Demo campus data plus accounts used on this phone. '
          'Changes are saved on this device only.',
          style: GoogleFonts.inter(
            fontSize: 12,
            height: 1.4,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  final String label;
  final int? value;
  const _Count({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value == null ? '…' : '$value',
        style: GoogleFonts.inter(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: AppColors.textPrimary,
        ),
      ),
      Text(
        '$label questions',
        style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
      ),
    ],
  );
}
