import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/demo_campus.dart';
import '../../state/campus_store.dart';
import 'officer_dashboard_screen.dart';
import 'staff_widgets.dart';

/// Searchable, filterable list of every student.
class StudentsScreen extends StatefulWidget {
  /// True when pushed from another screen (shows a back button).
  final bool standalone;
  const StudentsScreen({super.key, this.standalone = false});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  String _query = '';
  String _branch = 'All';
  String _sort = 'Readiness';

  @override
  Widget build(BuildContext context) {
    final all = context.watch<CampusStore>().students;
    final q = _query.toLowerCase();
    final list = all.where((s) {
      final branchOk = _branch == 'All' || shortBranch(s.branch) == _branch;
      final queryOk =
          q.isEmpty || s.name.toLowerCase().contains(q) || s.email.contains(q);
      return branchOk && queryOk;
    }).toList();
    switch (_sort) {
      case 'Readiness':
        list.sort((a, b) => (b.readiness ?? -1).compareTo(a.readiness ?? -1));
      case 'Name':
        list.sort((a, b) => a.name.compareTo(b.name));
      case 'Most active':
        list.sort((a, b) => b.quizzes.compareTo(a.quizzes));
    }

    return StaffPage(
      title: 'Students',
      subtitle: '${all.length} students · tap one for details',
      showBack: widget.standalone,
      children: [
        StaffSearchField(
          hint: 'Search by name or email',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 12),
        FilterChips(
          options: ['All', for (final b in DemoCampus.branches) shortBranch(b)],
          selected: _branch,
          onSelect: (v) => setState(() => _branch = v),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              '${list.length} shown',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            const Spacer(),
            PopupMenuButton<String>(
              initialValue: _sort,
              onSelected: (v) => setState(() => _sort = v),
              itemBuilder: (_) => [
                for (final s in ['Readiness', 'Name', 'Most active'])
                  PopupMenuItem(value: s, child: Text(s)),
              ],
              child: Row(
                children: [
                  const Icon(
                    Icons.sort_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Sort: $_sort',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (list.isEmpty)
          const EmptyState(
            icon: Icons.search_off_rounded,
            title: 'No students found',
            message: 'Try another name or branch.',
          )
        else
          StaffCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.border),
                  StudentTile(student: list[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
