import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/widgets.dart';
import '../models/user_data.dart';
import '../state/app_state.dart';
import 'coding_practice_setup_screen.dart';
import 'test_setup_screen.dart';

/// Topics are flagged when accuracy is below this.
const _target = 0.7;

class SkillGapScreen extends StatelessWidget {
  const SkillGapScreen({super.key});

  static Widget practiceFor(TopicStat t) => t.isCoding
      ? CodingPracticeSetupScreen(initialMode: t.topic)
      : TestSetupScreen(category: t.category.isEmpty ? null : t.category);

  static (String, Color, Color) _level(double acc) {
    if (acc < 0.5) return ('Priority', AppColors.error, AppColors.errorLight);
    if (acc < _target) {
      return ('Needs Practice', AppColors.warning, AppColors.warningLight);
    }
    return ('Strong', AppColors.success, AppColors.successLight);
  }

  @override
  Widget build(BuildContext context) {
    final stats = context.watch<AppState>().topicStats();
    final weak = stats.where((t) => t.accuracy < _target).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 36,
                  height: 36,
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
              const SizedBox(height: 16),
              Text(
                'Skill Gap',
                style: GoogleFonts.inter(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Your accuracy per topic, weakest first. Under ${(_target * 100).round()}% needs practice.',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),

              if (stats.isEmpty)
                const EmptyState(
                  icon: Icons.insights_rounded,
                  title: 'No data yet',
                  message:
                      'Finish a test or coding quiz and your topic accuracy will show up here.',
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          weak.isEmpty
                              ? 'Every topic you have tried is at target. Try a harder difficulty.'
                              : 'Improving these topics raises your placement readiness.',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      PillChip(
                        label: weak.isEmpty
                            ? 'All on track'
                            : '${weak.length} need attention',
                        bg: weak.isEmpty
                            ? AppColors.successLight
                            : AppColors.warningLight,
                        fg: weak.isEmpty
                            ? AppColors.success
                            : AppColors.warning,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'TOPICS',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textMuted,
                    letterSpacing: 0.1,
                  ),
                ),
                const SizedBox(height: 12),
                for (final t in stats) _TopicTile(stat: t),
                if (weak.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _NextStep(stat: weak.first),
                ],
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  final TopicStat stat;
  const _TopicTile({required this.stat});

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = SkillGapScreen._level(stat.accuracy);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stat.topic,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${stat.category} · ${stat.correct}/${stat.total} correct',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                PillChip(label: label, bg: bg, fg: fg),
                const SizedBox(width: 8),
                Text(
                  '${(stat.accuracy * 100).round()}%',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AppProgressBar(value: stat.accuracy, color: fg),
          ],
        ),
      ),
    );
  }
}

class _NextStep extends StatelessWidget {
  final TopicStat stat;
  const _NextStep({required this.stat});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withAlpha(60)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lightbulb_rounded,
                color: AppColors.primary,
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                'RECOMMENDED NEXT STEP',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                  letterSpacing: 0.08,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Practice ${stat.topic}',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            stat.isCoding
                ? 'Run another ${stat.topic} quiz.'
                : 'Take a ${stat.category} test. ${stat.topic} is your weakest topic there.',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          PrimaryButton(
            label: 'Start Practice →',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SkillGapScreen.practiceFor(stat),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
