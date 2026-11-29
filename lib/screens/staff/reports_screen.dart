import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/demo_campus.dart';
import '../../state/campus_store.dart';
import 'staff_widgets.dart';

/// Batch analytics for staff: readiness spread, branch averages,
/// the most common weak topics and recent activity.
class ReportsScreen extends StatelessWidget {
  final bool standalone;
  const ReportsScreen({super.key, this.standalone = false});

  static const _buckets = ['Below 40', '40–59', '60–79', '80+'];

  @override
  Widget build(BuildContext context) {
    final students = context
        .watch<CampusStore>()
        .myStudents
        .where((s) => s.active)
        .toList();
    final scored = students.where((s) => s.readiness != null).toList();
    final counts = List.filled(4, 0);
    for (final s in scored) {
      final r = s.readiness!;
      counts[r < 40
          ? 0
          : r < 60
          ? 1
          : r < 80
          ? 2
          : 3]++;
    }
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final activeWeek = students
        .where((s) => s.lastActive != null && s.lastActive!.isAfter(weekAgo))
        .length;
    final avg = scored.isEmpty
        ? 0
        : (scored.map((s) => s.readiness!).reduce((a, b) => a + b) /
                  scored.length)
              .round();

    final byBranch = <String, List<int>>{};
    for (final s in scored) {
      byBranch.putIfAbsent(s.branch, () => []).add(s.readiness!);
    }
    final topicCounts = <String, int>{};
    for (final s in students) {
      for (final t in s.weakTopics) {
        topicCounts[t] = (topicCounts[t] ?? 0) + 1;
      }
    }
    final topTopics = topicCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return StaffPage(
      title: 'Reports',
      subtitle: '${students.length} active students',
      showBack: standalone,
      children: [
        StatGrid(
          tiles: [
            StatTile(
              label: 'Average readiness',
              value: '$avg%',
              icon: Icons.trending_up_rounded,
            ),
            StatTile(
              label: 'Active this week',
              value: '$activeWeek / ${students.length}',
              icon: Icons.bolt_rounded,
            ),
            StatTile(
              label: 'Not started',
              value: '${students.length - scored.length}',
              icon: Icons.hourglass_empty_rounded,
            ),
            StatTile(
              label: 'Placement-ready (70%+)',
              value: '${scored.where((s) => s.readiness! >= 70).length}',
              icon: Icons.verified_outlined,
            ),
          ],
        ),
        const SectionTitle('Readiness spread'),
        StaffCard(
          padding: const EdgeInsets.fromLTRB(12, 20, 16, 12),
          child: SizedBox(height: 200, child: _SpreadChart(counts: counts)),
        ),
        const SectionTitle('Average by branch'),
        StaffCard(
          child: Column(
            children: [
              for (final b in DemoCampus.branches)
                if (byBranch[b] != null)
                  _BarRow(
                    label: shortBranch(b),
                    value:
                        (byBranch[b]!.reduce((x, y) => x + y) /
                                byBranch[b]!.length)
                            .round(),
                    count: byBranch[b]!.length,
                  ),
              for (final e in byBranch.entries)
                if (!DemoCampus.branches.contains(e.key))
                  _BarRow(
                    label: shortBranch(e.key),
                    value: (e.value.reduce((x, y) => x + y) / e.value.length)
                        .round(),
                    count: e.value.length,
                  ),
            ],
          ),
        ),
        const SectionTitle('Most common weak topics'),
        if (topTopics.isEmpty)
          const StaffCard(child: Text('Not enough quiz data yet.'))
        else
          StaffCard(
            child: Column(
              children: [
                for (final e in topTopics.take(6))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            e.key,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        PillChip(
                          label: '${e.value} students',
                          bg: AppColors.warningLight,
                          fg: AppColors.warning,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        const InfoBox(
          text:
              'Plan a group session on the top weak topic, then post a notice for students.',
        ),
      ],
    );
  }
}

/// One-series bar chart of how many students fall in each readiness band.
class _SpreadChart extends StatelessWidget {
  final List<int> counts;
  const _SpreadChart({required this.counts});

  @override
  Widget build(BuildContext context) {
    final maxY = (counts.reduce((a, b) => a > b ? a : b) + 2).toDouble();
    final axis = GoogleFonts.inter(fontSize: 11, color: AppColors.textMuted);
    return BarChart(
      BarChartData(
        maxY: maxY,
        gridData: FlGridData(
          drawVerticalLine: false,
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
              reservedSize: 28,
              interval: (maxY / 4).ceilToDouble().clamp(1, 100),
              getTitlesWidget: (v, _) => Text('${v.round()}', style: axis),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              getTitlesWidget: (v, _) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(ReportsScreen._buckets[v.toInt()], style: axis),
              ),
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.textPrimary,
            getTooltipItem: (group, _, rod, _) => BarTooltipItem(
              '${rod.toY.round()} students',
              GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < counts.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: counts[i].toDouble(),
                  width: 28,
                  color: AppColors.primary,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  final String label;
  final int value;
  final int count;
  const _BarRow({
    required this.label,
    required this.value,
    required this.count,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '($count)',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textMuted,
              ),
            ),
            const Spacer(),
            Text(
              '$value%',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        AppProgressBar(value: value / 100, height: 8),
      ],
    ),
  );
}
