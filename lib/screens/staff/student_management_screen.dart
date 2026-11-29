import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/academics.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/campus.dart';
import '../../state/campus_store.dart';
import 'staff_widgets.dart';
import 'student_detail_screen.dart';
import 'user_editor_screen.dart';

/// Admin: every student with readiness, filtered by course, batch and status,
/// with edit controls.
class StudentManagementScreen extends StatefulWidget {
  const StudentManagementScreen({super.key});

  @override
  State<StudentManagementScreen> createState() =>
      _StudentManagementScreenState();
}

class _StudentManagementScreenState extends State<StudentManagementScreen> {
  String _query = '';
  String _course = 'All courses';
  String _batch = 'All batches';
  String _status = 'All';

  @override
  Widget build(BuildContext context) {
    final campus = context.watch<CampusStore>();
    final all = campus.students;
    final batches = {for (final s in all) s.batch}..remove('');
    final q = _query.toLowerCase();
    final list =
        all.where((s) {
            return (_course == 'All courses' || s.course == _course) &&
                (_batch == 'All batches' || s.batch == _batch) &&
                (_status == 'All' || (_status == 'Active') == s.active) &&
                (q.isEmpty ||
                    s.name.toLowerCase().contains(q) ||
                    s.email.contains(q));
          }).toList()
          ..sort((a, b) => (b.readiness ?? -1).compareTo(a.readiness ?? -1));
    final ready = list.where((s) => (s.readiness ?? 0) >= 70).length;

    return StaffPage(
      title: 'Students',
      subtitle:
          '${list.length} shown · $ready placement-ready (70%+) · avg ${campus.averageReadiness ?? '—'}%',
      showBack: true,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-student-admin',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const UserEditorScreen()),
        ),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add student'),
      ),
      children: [
        StaffSearchField(
          hint: 'Search by name or email',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _Select(
                value: _course,
                options: ['All courses', ...Academics.courses],
                onChanged: (v) => setState(() => _course = v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _Select(
                value: _batch,
                options: ['All batches', ...(batches.toList()..sort())],
                label: (b) => b == 'All batches' ? b : Academics.shortBatch(b),
                onChanged: (v) => setState(() => _batch = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FilterChips(
          options: const ['All', 'Active', 'Inactive'],
          selected: _status,
          onSelect: (v) => setState(() => _status = v),
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          const EmptyState(
            icon: Icons.search_off_rounded,
            title: 'No students found',
            message: 'Try another course, batch or name.',
          )
        else
          StaffCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < list.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.border),
                  _StudentRow(list[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _StudentRow extends StatelessWidget {
  final CampusUser s;
  const _StudentRow(this.s);

  @override
  Widget build(BuildContext context) {
    final campus = context.read<CampusStore>();
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => StudentDetailScreen(email: s.email)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Opacity(opacity: s.active ? 1 : 0.4, child: InitialsAvatar(s.name)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.name,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: s.active
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                    ),
                  ),
                  Text(
                    [
                      if (s.batch.isNotEmpty) Academics.shortBatch(s.batch),
                      if (s.course.isNotEmpty) s.course,
                    ].join(' · ').ifEmpty('No batch yet'),
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            ScoreBadge(s.readiness),
            PopupMenuButton<String>(
              tooltip: 'Edit',
              icon: const Icon(
                Icons.more_vert_rounded,
                color: AppColors.textMuted,
              ),
              onSelected: (v) {
                switch (v) {
                  case 'edit':
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => UserEditorScreen(user: s),
                      ),
                    );
                  case 'toggle':
                    campus.setActive(s.email, !s.active);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Edit details')),
                PopupMenuItem(
                  value: 'toggle',
                  child: Text(s.active ? 'Deactivate' : 'Reactivate'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _Select extends StatelessWidget {
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final String Function(String)? label;
  const _Select({
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
  });

  @override
  Widget build(BuildContext context) => Container(
    height: 40,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: options.contains(value) ? value : options.first,
        isExpanded: true,
        style: GoogleFonts.inter(fontSize: 13, color: AppColors.textPrimary),
        items: [
          for (final o in options)
            DropdownMenuItem(
              value: o,
              child: Text(label?.call(o) ?? o, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => v == null ? null : onChanged(v),
      ),
    ),
  );
}
