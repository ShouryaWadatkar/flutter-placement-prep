import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/widgets.dart';
import '../models/user_data.dart';
import '../state/app_state.dart';
import 'skill_gap_screen.dart';

/// History of all quizzes. Pass [kind] to show only tests or only coding.
class ProgressHistoryScreen extends StatelessWidget {
  final AttemptKind? kind;
  const ProgressHistoryScreen({super.key, this.kind});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final list = kind == null ? state.attempts : state.attemptsOf(kind!);
    final weak = state.topicStats().where((t) => t.accuracy < 0.7).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(switch (kind) {
          AttemptKind.coding => 'Coding History',
          AttemptKind.test => 'Test Reports',
          AttemptKind.interview => 'Interview History',
          null => 'Progress & History',
        }),
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              size: 18,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Row(
              children: [
                _StatCard(
                  label: 'Quizzes Done',
                  value: '${list.length}',
                  icon: Icons.quiz_outlined,
                ),
                const SizedBox(width: 10),
                _StatCard(
                  label: 'Avg Score',
                  value: list.isEmpty
                      ? '—'
                      : '${AppState.averagePercent(list)}%',
                  icon: Icons.trending_up_rounded,
                ),
                const SizedBox(width: 10),
                kind == null
                    ? _StatCard(
                        label: 'Day Streak',
                        value: '${state.streakDays()}',
                        icon: Icons.local_fire_department_rounded,
                      )
                    : _StatCard(
                        label: 'Best Score',
                        value: list.isEmpty
                            ? '—'
                            : '${AppState.bestPercent(list)}%',
                        icon: Icons.emoji_events_outlined,
                      ),
              ],
            ),
            if (kind == null && state.attempts.isNotEmpty) ...[
              const SizedBox(height: 20),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SkillGapScreen()),
                ),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.primary.withAlpha(60)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.insights_rounded,
                        color: AppColors.primary,
                        size: 24,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              weak == 0
                                  ? 'All topics on track'
                                  : '$weak topic${weak == 1 ? '' : 's'} need attention',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                            Text(
                              'Tap to see your skill gap analysis',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text(
              'Recent Sessions',
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            if (list.isEmpty)
              const EmptyState(
                icon: Icons.history_rounded,
                title: 'No sessions yet',
                message:
                    'Your finished tests and coding quizzes will be listed here.',
              )
            else
              for (final a in list) AttemptTile(attempt: a),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class AttemptTile extends StatelessWidget {
  final QuizAttempt attempt;
  const AttemptTile({super.key, required this.attempt});

  @override
  Widget build(BuildContext context) {
    final a = attempt;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    switch (a.kind) {
                      AttemptKind.coding => Icons.code_rounded,
                      AttemptKind.interview => Icons.mic_none_rounded,
                      AttemptKind.test => Icons.quiz_outlined,
                    },
                    color: AppColors.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.title,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        [
                          relativeDay(a.date),
                          if (a.detail.isNotEmpty) a.detail,
                        ].join(' · '),
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${a.correct} / ${a.total}',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AppProgressBar(value: a.percent / 100),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: AppColors.textSecondary,
              height: 1.3,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
