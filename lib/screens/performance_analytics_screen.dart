import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/widgets.dart';
import '../models/user_data.dart';
import '../state/app_state.dart';
import 'skill_gap_screen.dart';

class PerformanceAnalyticsScreen extends StatefulWidget {
  const PerformanceAnalyticsScreen({super.key});

  @override
  State<PerformanceAnalyticsScreen> createState() =>
      _PerformanceAnalyticsScreenState();
}

class _PerformanceAnalyticsScreenState
    extends State<PerformanceAnalyticsScreen> {
  static const _periods = {'Week': 7, 'Month': 30, 'All Time': null};
  String _period = 'Month';

  @override
  Widget build(BuildContext context) {
    final all = context.watch<AppState>().attempts;
    final now = DateTime.now();
    final days = _periods[_period];
    final cutoff = days == null
        ? null
        : DateTime(
            now.year,
            now.month,
            now.day,
          ).subtract(Duration(days: days - 1));
    // Oldest first, for the chart.
    final list = all
        .where((a) => cutoff == null || !a.date.isBefore(cutoff))
        .toList()
        .reversed
        .toList();

    final solved = list.fold<int>(0, (s, a) => s + a.answered);
    final spanDays =
        days ??
        (list.isEmpty
            ? 1
            : now
                      .difference(
                        DateTime(
                          list.first.date.year,
                          list.first.date.month,
                          list.first.date.day,
                        ),
                      )
                      .inDays +
                  1);
    final perDay = solved / spanDays;
    final topics = AppState.topicStatsOf(list);
    final strong = topics.reversed
        .where((t) => t.accuracy >= 0.7)
        .take(3)
        .toList();
    final weak = topics.where((t) => t.accuracy < 0.7).take(3).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        size: 20,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Performance Analytics',
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "Understand how you're improving.",
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SelectChipGroup(
                options: _periods.keys.toList(),
                selected: _period,
                onSelect: (p) => setState(() => _period = p),
              ),
              const SizedBox(height: 24),

              _heading('Score Trend'),
              const SizedBox(height: 12),
              _card(
                list.length < 2
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: Text(
                            list.isEmpty
                                ? 'No quizzes in this period yet.'
                                : 'Finish one more quiz to see a trend.',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      )
                    : SizedBox(height: 200, child: _ScoreChart(attempts: list)),
              ),
              const SizedBox(height: 24),

              _heading('Questions Answered'),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _statTile(
                      _period == 'All Time' ? 'All Time' : 'Last ${days!} days',
                      '$solved',
                      'answered',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _statTile(
                      'Average Per Day',
                      perDay >= 10
                          ? perDay.round().toString()
                          : perDay.toStringAsFixed(1),
                      'q / day',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              _heading('Strongest Topics'),
              const SizedBox(height: 12),
              _card(
                strong.isEmpty
                    ? _note(
                        'Topics where you score 70% or more will appear here.',
                      )
                    : Column(children: [for (final t in strong) _topicBar(t)]),
              ),
              const SizedBox(height: 24),

              _heading('Needs Improvement'),
              const SizedBox(height: 12),
              _card(
                Column(
                  children: [
                    if (weak.isEmpty)
                      _note('Nothing below 70% in this period.')
                    else
                      for (final t in weak) _topicBar(t),
                    const Divider(color: AppColors.border, height: 1),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'See every topic and what to practise',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SkillGapScreen(),
                            ),
                          ),
                          child: Text(
                            'View Skill Gap →',
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String t) => Text(
    t,
    style: GoogleFonts.inter(
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: AppColors.textPrimary,
    ),
  );

  Widget _card(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: child,
  );

  Widget _note(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text(
      t,
      style: GoogleFonts.inter(fontSize: 13, color: AppColors.textSecondary),
    ),
  );

  Widget _statTile(String label, String value, String unit) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              unit,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _topicBar(TopicStat t) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                t.topic,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              '${(t.accuracy * 100).round()}%',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AppProgressBar(value: t.accuracy, height: 8),
      ],
    ),
  );
}

/// Score (%) of each quiz in order, oldest on the left.
class _ScoreChart extends StatelessWidget {
  final List<QuizAttempt> attempts;
  const _ScoreChart({required this.attempts});

  @override
  Widget build(BuildContext context) {
    final axisStyle = GoogleFonts.inter(
      fontSize: 11,
      color: AppColors.textMuted,
    );
    return LineChart(
      LineChartData(
        // A little padding so the end dots are not clipped.
        minX: -0.2,
        maxX: attempts.length - 0.8,
        minY: 0,
        maxY: 100,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: 25,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: AppColors.border, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 25,
              reservedSize: 40,
              getTitlesWidget: (v, _) =>
                  Text('${v.round()}%', style: axisStyle),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 24,
              getTitlesWidget: (v, _) {
                final i = v.round();
                // Label at most ~5 points so labels never collide.
                final step = (attempts.length / 5).ceil();
                if (i != v || i % step != 0) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('#${i + 1}', style: axisStyle),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => AppColors.textPrimary,
            getTooltipItems: (spots) => spots.map((s) {
              final a = attempts[s.x.round()];
              return LineTooltipItem(
                '${a.percent}%\n',
                GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                children: [
                  TextSpan(
                    text: '${a.title}\n${relativeDay(a.date)}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: Colors.white70,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: [
              for (var i = 0; i < attempts.length; i++)
                FlSpot(i.toDouble(), attempts[i].percent.toDouble()),
            ],
            color: AppColors.primary,
            barWidth: 2,
            isCurved: false,
            dotData: FlDotData(
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                radius: 4,
                color: AppColors.primary,
                strokeWidth: 2,
                strokeColor: AppColors.surface,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.primary.withAlpha(25),
            ),
          ),
        ],
      ),
    );
  }
}
