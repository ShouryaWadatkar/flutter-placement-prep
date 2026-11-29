import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/demo_campus.dart';
import '../../models/campus.dart';
import '../../state/campus_store.dart';
import 'officer_dashboard_screen.dart';
import 'staff_widgets.dart';

/// Company drives: open ones first, with how many students qualify.
class DrivesScreen extends StatelessWidget {
  final bool standalone;
  const DrivesScreen({super.key, this.standalone = false});

  @override
  Widget build(BuildContext context) {
    final drives = context.watch<CampusStore>().drives;
    final open = drives.where((d) => d.isOpen).toList();
    final closed = drives.where((d) => !d.isOpen).toList();
    return StaffPage(
      title: 'Placement Drives',
      subtitle: '${open.length} open · ${closed.length} closed',
      showBack: standalone,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'drives_screen-fab',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DriveEditorScreen()),
        ),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          'New drive',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
      children: [
        if (drives.isEmpty)
          const EmptyState(
            icon: Icons.work_outline_rounded,
            title: 'No drives yet',
            message: 'Tap "New drive" to post one.',
          ),
        for (final d in open) ...[
          DriveCard(drive: d),
          const SizedBox(height: 12),
        ],
        if (closed.isNotEmpty) ...[
          const SectionTitle('Closed'),
          for (final d in closed) ...[
            DriveCard(drive: d),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }
}

class DriveCard extends StatelessWidget {
  final PlacementDrive drive;
  const DriveCard({super.key, required this.drive});

  @override
  Widget build(BuildContext context) {
    final d = drive;
    final eligible = context.watch<CampusStore>().eligibleFor(d).length;
    final daysLeft = d.deadline.difference(DateTime.now()).inDays;
    return StaffCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DriveDetailScreen(id: d.id)),
      ),
      child: Opacity(
        opacity: d.isOpen ? 1 : 0.6,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    d.company.isEmpty ? '?' : d.company[0],
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.company,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        d.jobRole,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '₹${d.packageLpa.toStringAsFixed(1)} LPA',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Tag(
                  Icons.event_outlined,
                  d.isOpen
                      ? (daysLeft <= 0
                            ? 'Closes today'
                            : 'Closes in $daysLeft days')
                      : 'Closed ${shortDate(d.deadline)}',
                ),
                _Tag(
                  Icons.trending_up_rounded,
                  'Min ${d.minReadiness}% readiness',
                ),
                _Tag(Icons.groups_outlined, '$eligible eligible'),
                if (d.branches.isNotEmpty)
                  _Tag(
                    Icons.school_outlined,
                    d.branches.map(shortBranch).join(', '),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final IconData icon;
  final String label;
  const _Tag(this.icon, this.label);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.surfaceVariant,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.border),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.textSecondary),
        const SizedBox(width: 5),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    ),
  );
}

/// Drive details with the ranked list of eligible students.
class DriveDetailScreen extends StatelessWidget {
  final String id;
  const DriveDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    final campus = context.watch<CampusStore>();
    final d = campus.drives.where((x) => x.id == id).firstOrNull;
    if (d == null) {
      return const StaffPage(
        title: 'Drive',
        showBack: true,
        children: [Text('This drive was deleted.')],
      );
    }
    final eligible = campus.eligibleFor(d);
    return StaffPage(
      title: d.company,
      showBack: true,
      trailing: PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert_rounded, color: AppColors.textPrimary),
        onSelected: (v) async {
          if (v == 'edit') {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => DriveEditorScreen(drive: d)),
            );
          } else if (await _confirmDelete(context, d.company)) {
            await campus.deleteDrive(d.id);
            if (context.mounted) Navigator.pop(context);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'edit', child: Text('Edit drive')),
          PopupMenuItem(value: 'delete', child: Text('Delete drive')),
        ],
      ),
      children: [
        DriveCard(drive: d),
        if (d.notes.isNotEmpty) ...[
          const SizedBox(height: 12),
          StaffCard(
            child: Text(
              d.notes,
              style: GoogleFonts.inter(
                fontSize: 14,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
        SectionTitle('Eligible students', action: '${eligible.length}'),
        if (eligible.isEmpty)
          const StaffCard(child: Text('No student meets the criteria yet.'))
        else
          StaffCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [for (final s in eligible) StudentTile(student: s)],
            ),
          ),
      ],
    );
  }
}

Future<bool> _confirmDelete(BuildContext context, String what) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        'Delete $what?',
        style: GoogleFonts.inter(fontWeight: FontWeight.w700),
      ),
      content: const Text('This removes it for everyone on this device.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete', style: TextStyle(color: AppColors.error)),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Create or edit a drive.
class DriveEditorScreen extends StatefulWidget {
  final PlacementDrive? drive;
  const DriveEditorScreen({super.key, this.drive});

  @override
  State<DriveEditorScreen> createState() => _DriveEditorScreenState();
}

class _DriveEditorScreenState extends State<DriveEditorScreen> {
  late final _company = TextEditingController(
    text: widget.drive?.company ?? '',
  );
  late final _role = TextEditingController(text: widget.drive?.jobRole ?? '');
  late final _package = TextEditingController(
    text: widget.drive?.packageLpa.toString() ?? '',
  );
  late final _notes = TextEditingController(text: widget.drive?.notes ?? '');
  late DateTime _deadline =
      widget.drive?.deadline ?? DateTime.now().add(const Duration(days: 14));
  late double _minReadiness = (widget.drive?.minReadiness ?? 50).toDouble();
  late final Set<String> _branches = {...?widget.drive?.branches};
  String? _error;

  @override
  void dispose() {
    for (final c in [_company, _role, _package, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final pkg = double.tryParse(_package.text.trim());
    if (_company.text.trim().isEmpty ||
        _role.text.trim().isEmpty ||
        pkg == null ||
        pkg <= 0) {
      setState(
        () => _error = 'Company, role and a package above 0 are required.',
      );
      return;
    }
    await context.read<CampusStore>().saveDrive(
      PlacementDrive(
        id: widget.drive?.id ?? CampusStore.newId('drive'),
        company: _company.text.trim(),
        jobRole: _role.text.trim(),
        packageLpa: pkg,
        deadline: _deadline,
        minReadiness: _minReadiness.round(),
        branches: _branches.toList(),
        notes: _notes.text.trim(),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final eligiblePreview = context
        .watch<CampusStore>()
        .students
        .where(
          (s) =>
              s.active &&
              (s.readiness ?? 0) >= _minReadiness.round() &&
              (_branches.isEmpty || _branches.contains(s.branch)),
        )
        .length;
    return StaffPage(
      title: widget.drive == null ? 'New drive' : 'Edit drive',
      showBack: true,
      children: [
        AppTextField(
          label: 'Company',
          hint: 'e.g. Infosys',
          controller: _company,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Job role',
          hint: 'e.g. Systems Engineer',
          controller: _role,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Package (LPA)',
          hint: 'e.g. 4.5',
          controller: _package,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        const SizedBox(height: 16),
        Text(
          'Registration deadline',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        StaffCard(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _deadline,
              firstDate: DateTime.now().subtract(const Duration(days: 365)),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (picked != null) setState(() => _deadline = picked);
          },
          child: Row(
            children: [
              const Icon(Icons.event_outlined, color: AppColors.primary),
              const SizedBox(width: 10),
              Text(
                '${shortDate(_deadline)} ${_deadline.year}',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.edit_calendar_outlined,
                size: 18,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Text(
              'Minimum readiness',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              '${_minReadiness.round()}%',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        Slider(
          value: _minReadiness,
          max: 90,
          divisions: 18,
          activeColor: AppColors.primary,
          onChanged: (v) => setState(() => _minReadiness = v),
        ),
        Text(
          'Eligible branches (none selected = all)',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in DemoCampus.branches)
              FilterChip(
                label: Text(shortBranch(b)),
                selected: _branches.contains(b),
                selectedColor: AppColors.primaryLight,
                checkmarkColor: AppColors.primary,
                onSelected: (on) =>
                    setState(() => on ? _branches.add(b) : _branches.remove(b)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Notes for students',
          hint: 'Rounds, documents, dress code…',
          controller: _notes,
        ),
        const SizedBox(height: 12),
        InfoBox(
          text: '$eligiblePreview students currently meet these criteria.',
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: GoogleFonts.inter(fontSize: 13, color: AppColors.error),
          ),
        ],
        const SizedBox(height: 20),
        PrimaryButton(
          label: widget.drive == null ? 'Post drive' : 'Save changes',
          onTap: _save,
        ),
      ],
    );
  }
}
