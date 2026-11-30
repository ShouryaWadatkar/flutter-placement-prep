import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/academics.dart';
import '../../core/theme.dart';
import '../../models/campus.dart';
import '../../state/app_state.dart';
import '../../state/campus_store.dart';
import 'drives_screen.dart';
import 'notices_screen.dart';
import 'staff_widgets.dart';
import 'student_detail_screen.dart';

/// Placement officer home: batch snapshot, students needing attention,
/// upcoming drives and latest notices.
class OfficerDashboardScreen extends StatelessWidget {
  final bool standalone;
  const OfficerDashboardScreen({super.key, this.standalone = false});

  @override
  Widget build(BuildContext context) {
    final campus = context.watch<CampusStore>();
    final name = context.watch<AppState>().profile?.firstName ?? 'there';
    final students = campus.myStudents.where((s) => s.active).toList();
    final scored = students.where((s) => s.readiness != null).toList();
    final avg = scored.isEmpty
        ? 0
        : (scored.map((s) => s.readiness!).reduce((a, b) => a + b) /
                  scored.length)
              .round();
    final ready = scored.where((s) => s.readiness! >= 70).length;
    final openDrives = campus.drives.where((d) => d.isOpen).toList();
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final attention =
        students
            .where(
              (s) =>
                  (s.readiness ?? 0) < 50 ||
                  s.lastActive == null ||
                  s.lastActive!.isBefore(weekAgo),
            )
            .toList()
          ..sort((a, b) => (a.readiness ?? -1).compareTo(b.readiness ?? -1));

    return StaffPage(
      title: 'Hi, $name',
      subtitle: campus.myBatches.isEmpty
          ? 'Faculty · campus overview'
          : 'Faculty · your ${campus.myBatches.length} batches: ${campus.myBatches.map(Academics.shortBatch).join(', ')}',
      showBack: standalone,
      children: [
        StatGrid(
          tiles: [
            StatTile(
              label: 'Active students',
              value: '${students.length}',
              icon: Icons.groups_outlined,
            ),
            StatTile(
              label: 'Average readiness',
              value: '$avg%',
              icon: Icons.trending_up_rounded,
            ),
            StatTile(
              label: 'Placement-ready (70%+)',
              value: '$ready',
              icon: Icons.verified_outlined,
            ),
            StatTile(
              label: 'Open drives',
              value: '${openDrives.length}',
              icon: Icons.work_outline_rounded,
            ),
          ],
        ),
        SectionTitle('Needs attention', action: '${attention.length} students'),
        if (attention.isEmpty)
          const StaffCard(child: Text('Everyone is on track.'))
        else
          StaffCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                for (final s in attention.take(5))
                  StudentTile(student: s, showReason: true),
              ],
            ),
          ),
        SectionTitle(
          'Upcoming drives',
          action: 'All',
          onAction: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const DrivesScreen(standalone: true),
            ),
          ),
        ),
        if (openDrives.isEmpty)
          const StaffCard(
            child: Text('No open drives. Add one from the Drives tab.'),
          )
        else
          for (final d in openDrives.take(2)) ...[
            DriveCard(drive: d),
            const SizedBox(height: 12),
          ],
        SectionTitle(
          'Latest notices',
          action: 'All',
          onAction: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const NoticesScreen(standalone: true),
            ),
          ),
        ),
        for (final n in campus.announcements.take(2)) ...[
          NoticeCard(notice: n),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// One student row: avatar, name, branch/year and readiness.
class StudentTile extends StatelessWidget {
  final CampusUser student;
  final bool showReason;
  const StudentTile({
    super.key,
    required this.student,
    this.showReason = false,
  });

  String get _reason {
    final s = student;
    if (s.lastActive == null) return 'Has not taken any quiz';
    final days = DateTime.now().difference(s.lastActive!).inDays;
    if (days >= 7) return 'Inactive for $days days';
    return 'Readiness below 50%';
  }

  @override
  Widget build(BuildContext context) {
    final s = student;
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => StudentDetailScreen(email: s.email)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            InitialsAvatar(s.name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          s.name,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (!s.demo) ...[
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.phone_android_rounded,
                          size: 14,
                          color: AppColors.textMuted,
                        ),
                      ],
                      if (!s.active) ...[
                        const SizedBox(width: 6),
                        Text(
                          'Deactivated',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    showReason
                        ? _reason
                        : '${shortBranch(s.branch)} · ${s.year.isEmpty ? '—' : s.year.split(' ').take(2).join(' ')}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            ScoreBadge(s.readiness),
          ],
        ),
      ),
    );
  }
}
