import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/widgets.dart';
import '../models/resume.dart';
import '../state/app_state.dart';

/// Field labels and hints per list section.
const _fields = {
  ResumeSection.education: (
    'Degree',
    'B.Tech in Computer Science',
    'Institute',
    'National Institute of Technology',
    'Years · score',
    '2022 – 2026 · CGPA 8.4',
    'Highlights (one per line, optional)',
  ),
  ResumeSection.experience: (
    'Role',
    'Software Engineering Intern',
    'Company',
    'Acme Corp',
    'Period',
    'May – Jul 2025',
    'What you achieved (one per line, use numbers)',
  ),
  ResumeSection.projects: (
    'Project name',
    'Placement Prep App',
    'Tech used',
    'Flutter, Dart, Firebase',
    'Year',
    '2025',
    'What it does and your impact (one per line)',
  ),
  ResumeSection.certifications: (
    'Certificate',
    'Data Structures Specialization',
    'Issued by',
    'Coursera',
    'Year',
    '2024',
    'Details (optional)',
  ),
};

const _icons = {
  ResumeSection.education: Icons.school_outlined,
  ResumeSection.experience: Icons.work_outline_rounded,
  ResumeSection.projects: Icons.folder_open_rounded,
  ResumeSection.certifications: Icons.verified_outlined,
};

/// List of entries for one resume section, with add / edit / delete / reorder.
class ResumeSectionScreen extends StatelessWidget {
  final ResumeSection section;
  const ResumeSectionScreen({super.key, required this.section});

  @override
  Widget build(BuildContext context) {
    if (section == ResumeSection.skills) return const _SkillsEditor();
    final state = context.watch<AppState>();
    final resume = state.resume;
    final list = resume.entries(section);

    Future<void> save(List<ResumeEntry> l) =>
        state.saveResume(resume.withEntries(section, l));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(section.label)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'resume-${section.name}',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          'Add',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        onPressed: () async {
          final e = await _editEntry(context, section, null);
          if (e != null) await save([...list, e]);
        },
      ),
      body: list.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(20),
              child: EmptyState(
                icon: _icons[section]!,
                title: 'No ${section.label.toLowerCase()} yet',
                message: 'Tap "Add" to add your first entry.',
              ),
            )
          : ReorderableListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              itemCount: list.length,
              onReorderItem: (from, to) {
                final l = [...list];
                l.insert(to, l.removeAt(from));
                save(l);
              },
              itemBuilder: (context, i) {
                final e = list[i];
                return Padding(
                  key: ValueKey('$i-${e.title}'),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Material(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final edited = await _editEntry(context, section, e);
                        if (edited != null) save([...list]..[i] = edited);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            Icon(_icons[section], color: AppColors.primary),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    e.title,
                                    style: GoogleFonts.inter(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  if (e.subtitle.isNotEmpty ||
                                      e.period.isNotEmpty)
                                    Text(
                                      [
                                        e.subtitle,
                                        e.period,
                                      ].where((x) => x.isNotEmpty).join(' · '),
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.textMuted,
                              ),
                              onPressed: () => save([...list]..removeAt(i)),
                            ),
                            ReorderableDragStartListener(
                              index: i,
                              child: const Icon(
                                Icons.drag_indicator_rounded,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

Future<ResumeEntry?> _editEntry(
  BuildContext context,
  ResumeSection section,
  ResumeEntry? existing,
) {
  return showModalBottomSheet<ResumeEntry>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _EntryForm(section: section, existing: existing),
  );
}

class _EntryForm extends StatefulWidget {
  final ResumeSection section;
  final ResumeEntry? existing;
  const _EntryForm({required this.section, this.existing});

  @override
  State<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<_EntryForm> {
  late final _title = TextEditingController(text: widget.existing?.title ?? '');
  late final _subtitle = TextEditingController(
    text: widget.existing?.subtitle ?? '',
  );
  late final _period = TextEditingController(
    text: widget.existing?.period ?? '',
  );
  late final _details = TextEditingController(
    text: widget.existing?.details ?? '',
  );
  String? _error;

  @override
  void dispose() {
    for (final c in [_title, _subtitle, _period, _details]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = _fields[widget.section]!;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        20 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              '${widget.existing == null ? 'Add' : 'Edit'} ${widget.section.label.toLowerCase()}',
              style: GoogleFonts.inter(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: f.$1,
              hint: f.$2,
              controller: _title,
              errorText: _error,
            ),
            const SizedBox(height: 12),
            AppTextField(label: f.$3, hint: f.$4, controller: _subtitle),
            const SizedBox(height: 12),
            AppTextField(label: f.$5, hint: f.$6, controller: _period),
            const SizedBox(height: 12),
            Text(
              f.$7,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _details,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: 'e.g. Cut load time by 40% with caching',
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Save',
              onTap: () {
                if (_title.text.trim().isEmpty) {
                  setState(() => _error = 'This field is required');
                  return;
                }
                Navigator.pop(
                  context,
                  ResumeEntry(
                    title: _title.text.trim(),
                    subtitle: _subtitle.text.trim(),
                    period: _period.text.trim(),
                    details: _details.text.trim(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Skills as removable chips plus quick suggestions.
class _SkillsEditor extends StatefulWidget {
  const _SkillsEditor();

  @override
  State<_SkillsEditor> createState() => _SkillsEditorState();
}

class _SkillsEditorState extends State<_SkillsEditor> {
  final _input = TextEditingController();
  static const _suggestions = [
    'Java',
    'Python',
    'C++',
    'JavaScript',
    'SQL',
    'Data Structures',
    'Algorithms',
    'Git',
    'Flutter',
    'React',
    'HTML & CSS',
    'REST APIs',
    'Excel',
    'Communication',
    'Teamwork',
    'Problem Solving',
  ];

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final resume = state.resume;
    final skills = resume.skills;

    Future<void> add(String s) async {
      final v = s.trim();
      if (v.isEmpty || skills.any((x) => x.toLowerCase() == v.toLowerCase())) {
        return;
      }
      await state.saveResume(resume.copyWith(skills: [...skills, v]));
      _input.clear();
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Skills')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '${skills.length} added · aim for at least 5',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  textInputAction: TextInputAction.done,
                  onSubmitted: add,
                  decoration: const InputDecoration(
                    hintText: 'Type a skill and press Add',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: () => add(_input.text),
                  style: ElevatedButton.styleFrom(
                    // The app theme makes buttons full-width; this one sits in a row.
                    minimumSize: const Size(0, 48),
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Add'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in skills)
                InputChip(
                  label: Text(s),
                  backgroundColor: AppColors.primaryLight,
                  labelStyle: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                  side: BorderSide.none,
                  onDeleted: () => state.saveResume(
                    resume.copyWith(skills: [...skills]..remove(s)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'SUGGESTIONS',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _suggestions.where((s) => !skills.contains(s)))
                ActionChip(
                  label: Text('+ $s'),
                  labelStyle: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                  backgroundColor: AppColors.surface,
                  side: const BorderSide(color: AppColors.border),
                  onPressed: () => add(s),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
