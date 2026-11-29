import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../data/question_bank.dart';
import '../../models/campus.dart';
import '../../state/app_state.dart';
import '../../state/campus_store.dart';
import '../../data/cloud.dart';
import 'faculty_management_screen.dart';
import 'staff_widgets.dart';
import 'student_management_screen.dart';
import 'user_editor_screen.dart';

/// Admin home: totals for users, activity, drives and the question bank.
class AdminOverviewScreen extends StatelessWidget {
  const AdminOverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final campus = context.watch<CampusStore>();
    final name = context.watch<AppState>().profile?.firstName ?? 'Admin';
    final users = campus.users;
    int countOf(UserRole r) => users.where((u) => u.role == r).length;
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
              label: 'Faculty',
              value: '${countOf(UserRole.officer)}',
              icon: Icons.badge_outlined,
            ),
            StatTile(
              label: 'Average readiness',
              value: campus.averageReadiness == null
                  ? '—'
                  : '${campus.averageReadiness}%',
              icon: Icons.speed_rounded,
            ),
            StatTile(
              label: 'Active this week',
              value: '${campus.activeThisWeek}',
              icon: Icons.trending_up_rounded,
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
        const SectionTitle('Quick actions'),
        StaffCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            children: [
              _Action(
                icon: Icons.person_add_alt_1_rounded,
                title: 'Add user',
                subtitle: 'Create a student, faculty or admin account',
                page: const UserEditorScreen(),
              ),
              const Divider(height: 1, color: AppColors.border),
              _Action(
                icon: Icons.badge_outlined,
                title: 'Faculty management',
                subtitle: 'Subject areas, batches and batch load',
                page: const FacultyManagementScreen(),
              ),
              const Divider(height: 1, color: AppColors.border),
              _Action(
                icon: Icons.school_outlined,
                title: 'Student management',
                subtitle: 'Readiness by course and batch, edit records',
                page: const StudentManagementScreen(),
              ),
            ],
          ),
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
        if (Cloud.instance == null) ...[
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
      ],
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget page;
  const _Action({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.page,
  });

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.primary, size: 20),
      ),
      title: Text(
        title,
        style: GoogleFonts.inter(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textMuted,
      ),
      onTap: () =>
          Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
    ),
  );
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
