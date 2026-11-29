import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/demo_campus.dart';
import '../../state/campus_store.dart';
import '../../core/academics.dart';
import '../../models/campus.dart';
import '../../state/app_state.dart';
import 'officer_dashboard_screen.dart';
import 'user_editor_screen.dart';
import 'staff_widgets.dart';

/// Searchable, filterable list of students: a faculty member's own batches,
/// or every student for admins and faculty with no batch yet.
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
    final campus = context.watch<CampusStore>();
    final all = campus.myStudents;
    final batches = campus.myBatches;
    final isFaculty = context.watch<AppState>().role == UserRole.officer;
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
      subtitle: batches.isEmpty
          ? '${all.length} students · tap one for details'
          : '${all.length} students in your ${batches.length == 1 ? 'batch' : '${batches.length} batches'}',
      showBack: widget.standalone,
      floatingActionButton: isFaculty
          ? FloatingActionButton.extended(
              heroTag: 'add-student',
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              onPressed: () => _addStudent(context),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add student'),
            )
          : null,
      children: [
        if (batches.isNotEmpty) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final b in batches)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    Academics.shortBatch(b),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ] else if (isFaculty) ...[
          Text(
            'No batches assigned to you yet, so you see every student. '
            'Ask an admin to assign your batches in Faculty management.',
            style: GoogleFonts.inter(
              fontSize: 12,
              height: 1.4,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 12),
        ],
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

/// Faculty "Add student": create a new account in one of their batches, or
/// move an existing student into one.
void _addStudent(BuildContext context) {
  final campus = context.read<CampusStore>();
  final batches = campus.myBatches;
  showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.person_add_alt_1_rounded,
                color: AppColors.primary,
              ),
              title: const Text('Create a new student account'),
              subtitle: const Text('They get an email to set a password'),
              onTap: () {
                Navigator.pop(sheet);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => UserEditorScreen(
                      initialBatch: batches.isEmpty ? null : batches.first,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              enabled: batches.isNotEmpty,
              leading: const Icon(
                Icons.group_add_outlined,
                color: AppColors.primary,
              ),
              title: const Text('Add an existing student to my batch'),
              subtitle: Text(
                batches.isEmpty
                    ? 'Needs a batch assigned to you by an admin'
                    : 'Moves them into one of your batches',
              ),
              onTap: () {
                Navigator.pop(sheet);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const _AddToBatchScreen()),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _AddToBatchScreen extends StatefulWidget {
  const _AddToBatchScreen();

  @override
  State<_AddToBatchScreen> createState() => _AddToBatchScreenState();
}

class _AddToBatchScreenState extends State<_AddToBatchScreen> {
  String _query = '';

  Future<void> _add(CampusUser s) async {
    final campus = context.read<CampusStore>();
    final batches = campus.myBatches;
    final batch = batches.length == 1
        ? batches.first
        : await showDialog<String>(
            context: context,
            builder: (d) => SimpleDialog(
              title: Text('Add ${s.name} to'),
              children: [
                for (final b in batches)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(d, b),
                    child: Text(Academics.shortBatch(b)),
                  ),
              ],
            ),
          );
    if (batch == null || !mounted) return;
    final error = await campus.addToBatch(s, batch);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? '${s.name} added to ${Academics.shortBatch(batch)}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final campus = context.watch<CampusStore>();
    final mine = campus.myBatches.toSet();
    final q = _query.toLowerCase();
    final others =
        campus.students
            .where((s) => s.active && !mine.contains(s.batch))
            .where(
              (s) =>
                  q.isEmpty ||
                  s.name.toLowerCase().contains(q) ||
                  s.email.contains(q),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return StaffPage(
      title: 'Add to my batch',
      subtitle: 'Students not in your batches',
      showBack: true,
      children: [
        StaffSearchField(
          hint: 'Search by name or email',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 12),
        if (others.isEmpty)
          const EmptyState(
            icon: Icons.search_off_rounded,
            title: 'No students found',
            message: 'Everyone matching is already in your batches.',
          )
        else
          StaffCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (var i = 0; i < others.length; i++) ...[
                    if (i > 0)
                      const Divider(height: 1, color: AppColors.border),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: InitialsAvatar(others[i].name),
                      title: Text(others[i].name),
                      subtitle: Text(
                        others[i].batch.isEmpty
                            ? 'No batch'
                            : Academics.shortBatch(others[i].batch),
                      ),
                      trailing: TextButton(
                        onPressed: () => _add(others[i]),
                        child: const Text('Add'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
