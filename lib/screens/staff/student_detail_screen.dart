import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../state/app_state.dart';
import '../../state/campus_store.dart';
import 'drives_screen.dart';
import 'staff_widgets.dart';

/// One student's scores, weak topics and the drives they qualify for.
class StudentDetailScreen extends StatelessWidget {
  final String email;
  const StudentDetailScreen({super.key, required this.email});

  @override
  Widget build(BuildContext context) {
    final campus = context.watch<CampusStore>();
    final s = campus.users.where((u) => u.email == email).firstOrNull;
    if (s == null) {
      return const StaffPage(
        title: 'Student',
        showBack: true,
        children: [Text('This account no longer exists.')],
      );
    }
    final drives = campus.drives
        .where((d) => d.isOpen && d.isEligible(s))
        .toList();

    String pct(int? v) => v == null ? '—' : '$v%';
    return StaffPage(
      title: 'Student',
      showBack: true,
      children: [
        StaffCard(
          child: Row(
            children: [
              InitialsAvatar(s.name, radius: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name,
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.email,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [s.branch, s.year].where((x) => x.isNotEmpty).join(' · '),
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
        const SizedBox(height: 16),
        StatGrid(
          tiles: [
            StatTile(
              label: 'Aptitude average',
              value: pct(s.aptitude),
              icon: Icons.bar_chart_rounded,
            ),
            StatTile(
              label: 'Coding average',
              value: pct(s.coding),
              icon: Icons.code_rounded,
            ),
            StatTile(
              label: 'Quizzes taken',
              value: '${s.quizzes}',
              icon: Icons.quiz_outlined,
            ),
            StatTile(
              label: 'Last active',
              value: s.lastActive == null
                  ? 'Never'
                  : relativeDay(s.lastActive!),
              icon: Icons.schedule_rounded,
            ),
          ],
        ),
        const SectionTitle('Weakest topics'),
        if (s.weakTopics.isEmpty)
          const StaffCard(child: Text('Not enough quiz data yet.'))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in s.weakTopics)
                PillChip(
                  label: t,
                  bg: AppColors.warningLight,
                  fg: AppColors.warning,
                ),
            ],
          ),
        SectionTitle('Eligible open drives', action: '${drives.length}'),
        if (drives.isEmpty)
          const StaffCard(child: Text('Not eligible for any open drive yet.'))
        else
          for (final d in drives) ...[
            DriveCard(drive: d),
            const SizedBox(height: 12),
          ],
        if (!s.demo) ...[
          const SizedBox(height: 8),
          Text(
            'Real account used on this phone.',
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ],
    );
  }
}
