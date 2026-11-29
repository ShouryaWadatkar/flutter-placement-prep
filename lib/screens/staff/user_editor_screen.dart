import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/academics.dart';
import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../core/widgets.dart';
import '../../data/cloud.dart';
import '../../models/campus.dart';
import '../../state/app_state.dart';
import '../../state/campus_store.dart';
import 'staff_widgets.dart';

/// Add or edit an account. Admins can set any role, faculty subjects and
/// batches; faculty can only add students (into one of their batches) and
/// change a student's course, branch and year.
class UserEditorScreen extends StatefulWidget {
  /// The account to edit, or null to add a new one.
  final CampusUser? user;

  /// Role for a new account.
  final UserRole initialRole;

  /// Batch to put a new student in (faculty "Add student").
  final String? initialBatch;

  const UserEditorScreen({
    super.key,
    this.user,
    this.initialRole = UserRole.student,
    this.initialBatch,
  });

  @override
  State<UserEditorScreen> createState() => _UserEditorScreenState();
}

class _UserEditorScreenState extends State<UserEditorScreen> {
  late final _name = TextEditingController(text: widget.user?.name ?? '');
  late final _email = TextEditingController(text: widget.user?.email ?? '');
  late UserRole _role = widget.user?.role ?? widget.initialRole;
  late String _course = _pick(widget.user?.course, Academics.courses);
  late String _branch = _pick(
    widget.user?.branch ?? Academics.parseBatch(widget.initialBatch ?? '').$1,
    Academics.branches,
  );
  late String _year = _pick(
    widget.user?.year ?? Academics.parseBatch(widget.initialBatch ?? '').$2,
    Academics.years,
    fallback: 3,
  );
  late final Set<String> _subjects = {...?widget.user?.subjects};
  late final Set<String> _batches = {...?widget.user?.batches};
  String? _nameError, _emailError;
  bool _busy = false;

  bool get _isNew => widget.user == null;

  static String _pick(String? v, List<String> options, {int fallback = 0}) =>
      v != null && options.contains(v) ? v : options[fallback];

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final isAdmin = context.read<AppState>().role == UserRole.admin;
    setState(() {
      _nameError = isAdmin || _isNew ? Validators.name(_name.text) : null;
      _emailError = _isNew ? Validators.email(_email.text) : null;
    });
    if (_nameError != null || _emailError != null) return;
    setState(() => _busy = true);
    final campus = context.read<CampusStore>();
    // Faculty adding a student: the batch dropdown shows their first batch
    // until they pick another, so save that one.
    final mine = campus.myBatches;
    if (!isAdmin &&
        mine.isNotEmpty &&
        !mine.contains(Academics.batch(_branch, _year))) {
      final (branch, year) = Academics.parseBatch(mine.first);
      _branch = branch;
      _year = year;
    }
    final staff = _role == UserRole.officer;
    final base =
        widget.user ??
        CampusUser(
          email: _email.text.trim().toLowerCase(),
          name: '',
          demo: false,
        );
    final edited = CampusUser(
      uid: base.uid,
      email: base.email,
      name: _name.text.trim(),
      role: _role,
      active: base.active,
      college: base.college,
      course: _role == UserRole.student ? _course : '',
      branch: _role == UserRole.student ? _branch : '',
      year: _role == UserRole.student ? _year : '',
      subjects: staff ? _subjects.toList() : const [],
      batches: staff ? _batches.toList() : const [],
      demo: base.demo,
    );
    String? error;
    if (_isNew) {
      error = await campus.createUser(edited);
    } else {
      error = await campus.updateUser(edited);
      if (error == null && isAdmin && edited.role != widget.user!.role) {
        await campus.setRole(edited.email, edited.role);
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    final online = Cloud.instance != null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isNew
              ? online
                    ? 'Account created. ${edited.email} will get emails to verify the address and set a password.'
                    : 'Account created on this device.'
              : 'Changes saved.',
        ),
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AppState>().role == UserRole.admin;
    final myBatches = context.watch<CampusStore>().myBatches;
    final isMe = widget.user?.email == context.read<AppState>().profile?.email;
    // Faculty choose from their own batches when adding a student.
    final facultyBatches = !isAdmin && myBatches.isNotEmpty;

    return StaffPage(
      title: _isNew
          ? (isAdmin ? 'Add user' : 'Add student')
          : 'Edit ${widget.user!.role == UserRole.student ? 'student' : 'user'}',
      subtitle: _isNew && Cloud.instance != null
          ? 'They get an email to verify their address and set a password.'
          : null,
      showBack: true,
      children: [
        AppTextField(
          label: 'Full Name',
          hint: 'Alex Johnson',
          controller: _name,
          errorText: _nameError,
          enabled: isAdmin || _isNew,
        ),
        const SizedBox(height: 16),
        AppTextField(
          label: 'Email Address',
          hint: 'alex@college.edu',
          keyboardType: TextInputType.emailAddress,
          controller: _email,
          errorText: _emailError,
          enabled: _isNew,
        ),
        if (isAdmin && !isMe) ...[
          const SizedBox(height: 20),
          const _Label('Role'),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<UserRole>(
              segments: [
                for (final r in UserRole.values)
                  ButtonSegment(
                    value: r,
                    label: Text(r == UserRole.officer ? 'Faculty' : r.label),
                  ),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
              showSelectedIcon: false,
            ),
          ),
        ],
        if (_role == UserRole.student) ...[
          const SizedBox(height: 20),
          if (facultyBatches) ...[
            const _Label('Batch'),
            _Dropdown(
              value: myBatches.contains(Academics.batch(_branch, _year))
                  ? Academics.batch(_branch, _year)
                  : myBatches.first,
              options: myBatches,
              label: Academics.shortBatch,
              onChanged: (b) => setState(() {
                final (branch, year) = Academics.parseBatch(b);
                _branch = branch;
                _year = year;
              }),
            ),
          ] else ...[
            const _Label('Branch'),
            _Dropdown(
              value: _branch,
              options: Academics.branches,
              onChanged: (v) => setState(() => _branch = v),
            ),
            const SizedBox(height: 16),
            const _Label('Year'),
            _Dropdown(
              value: _year,
              options: Academics.years,
              onChanged: (v) => setState(() => _year = v),
            ),
          ],
          const SizedBox(height: 16),
          const _Label('Course'),
          _Dropdown(
            value: _course,
            options: Academics.courses,
            onChanged: (v) => setState(() => _course = v),
          ),
        ],
        if (_role == UserRole.officer && isAdmin) ...[
          const SizedBox(height: 20),
          const _Label('Subject areas'),
          _MultiChips(
            options: Academics.subjects,
            selected: _subjects,
            onToggle: (s) => setState(
              () => _subjects.contains(s)
                  ? _subjects.remove(s)
                  : _subjects.add(s),
            ),
          ),
          const SizedBox(height: 20),
          _Label('Batches (${_batches.length})'),
          _MultiChips(
            options: Academics.allBatches,
            selected: _batches,
            label: Academics.shortBatch,
            onToggle: (b) => setState(
              () => _batches.contains(b) ? _batches.remove(b) : _batches.add(b),
            ),
          ),
        ],
        const SizedBox(height: 28),
        PrimaryButton(
          label: _isNew ? 'Create account' : 'Save changes',
          loading: _busy,
          onTap: _save,
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    ),
  );
}

class _Dropdown extends StatelessWidget {
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;
  final String Function(String)? label;
  const _Dropdown({
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.border),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        items: [
          for (final o in options)
            DropdownMenuItem(
              value: o,
              child: Text(
                label?.call(o) ?? o,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
        ],
        onChanged: (v) => v == null ? null : onChanged(v),
      ),
    ),
  );
}

class _MultiChips extends StatelessWidget {
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final String Function(String)? label;
  const _MultiChips({
    required this.options,
    required this.selected,
    required this.onToggle,
    this.label,
  });

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in options)
        FilterChip(
          label: Text(label?.call(o) ?? o),
          selected: selected.contains(o),
          onSelected: (_) => onToggle(o),
          selectedColor: AppColors.primaryLight,
          checkmarkColor: AppColors.primary,
          labelStyle: GoogleFonts.inter(fontSize: 12),
          side: const BorderSide(color: AppColors.border),
          backgroundColor: AppColors.surface,
        ),
    ],
  );
}
