import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/academics.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/campus.dart';
import '../../state/campus_store.dart';
import 'staff_widgets.dart';
import 'user_editor_screen.dart';

/// Admin: faculty roster with subject areas, batches, batch load and status.
class FacultyManagementScreen extends StatefulWidget {
  const FacultyManagementScreen({super.key});

  @override
  State<FacultyManagementScreen> createState() =>
      _FacultyManagementScreenState();
}

class _FacultyManagementScreenState extends State<FacultyManagementScreen> {
  String _query = '';
  String _status = 'All';

  @override
  Widget build(BuildContext context) {
    final campus = context.watch<CampusStore>();
    final all = campus.faculty;
    final q = _query.toLowerCase();
    final list = all.where((f) {
      final statusOk = _status == 'All' || (_status == 'Active') == f.active;
      return statusOk &&
          (q.isEmpty ||
              f.name.toLowerCase().contains(q) ||
              f.email.contains(q) ||
              f.subjects.any((s) => s.toLowerCase().contains(q)));
    }).toList();
    final unassigned = campus.students.where((s) {
      final b = s.batch;
      return b.isNotEmpty && !all.any((f) => f.batches.contains(b));
    }).length;

    return StaffPage(
      title: 'Faculty',
      subtitle:
          '${all.length} faculty · $unassigned students in batches with no faculty',
      showBack: true,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add-faculty',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                const UserEditorScreen(initialRole: UserRole.officer),
          ),
        ),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add faculty'),
      ),
      children: [
        StaffSearchField(
          hint: 'Search by name, email or subject',
          onChanged: (v) => setState(() => _query = v),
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
            icon: Icons.badge_outlined,
            title: 'No faculty',
            message: 'Add faculty, or approve staff requests in Users.',
          )
        else
          for (final f in list) ...[
            _FacultyCard(f, load: campus.batchLoad(f)),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _FacultyCard extends StatelessWidget {
  final CampusUser f;
  final int load;
  const _FacultyCard(this.f, {required this.load});

  @override
  Widget build(BuildContext context) {
    TextStyle small(Color c) => GoogleFonts.inter(fontSize: 12, color: c);
    return StaffCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => UserEditorScreen(user: f)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Opacity(
                opacity: f.active ? 1 : 0.4,
                child: InitialsAvatar(f.name),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.name,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      f.email,
                      overflow: TextOverflow.ellipsis,
                      style: small(AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              _StatusPill(active: f.active),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            f.subjects.isEmpty
                ? 'No subject areas yet'
                : f.subjects.join(' · '),
            style: small(
              f.subjects.isEmpty ? AppColors.textMuted : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final b in f.batches)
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
                    Academics.shortBatch(b),
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Batch load: ${f.batches.length} batches · $load students',
            style: small(AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final bool active;
  const _StatusPill({required this.active});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: active ? AppColors.successLight : AppColors.surfaceVariant,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      active ? 'Active' : 'Inactive',
      style: GoogleFonts.inter(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: active ? AppColors.success : AppColors.textMuted,
      ),
    ),
  );
}
