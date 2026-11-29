import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/question_bank.dart';
import '../../models/questions.dart';
import '../../state/campus_store.dart';
import 'question_editor_screen.dart';
import 'staff_widgets.dart';

/// Admin: browse, add, edit and delete aptitude and coding questions.
class QuestionBankScreen extends StatefulWidget {
  const QuestionBankScreen({super.key});

  @override
  State<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends State<QuestionBankScreen> {
  bool _coding = false;
  String _filter = 'All';
  String _query = '';

  static const _categories = [
    'All',
    'Quantitative Aptitude',
    'Logical Reasoning',
    'Verbal Ability',
    'Technical',
  ];
  static const _shortCat = {
    'Quantitative Aptitude': 'Quant',
    'Logical Reasoning': 'Reasoning',
    'Verbal Ability': 'Verbal',
    'Technical': 'Technical',
  };

  @override
  Widget build(BuildContext context) {
    context.watch<CampusStore>(); // rebuild after edits
    final filters = _coding
        ? ['All', for (final m in CodingMode.values) m.label]
        : _categories.map((c) => _shortCat[c] ?? c).toList();

    return StaffPage(
      title: 'Question Bank',
      subtitle: 'Changes apply to new quizzes right away',
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'question_bank_screen-fab',
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => QuestionEditorScreen(coding: _coding),
          ),
        ),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          'Add question',
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
      children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('Aptitude'),
                icon: Icon(Icons.bar_chart_rounded),
              ),
              ButtonSegment(
                value: true,
                label: Text('Coding'),
                icon: Icon(Icons.code_rounded),
              ),
            ],
            selected: {_coding},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() {
              _coding = s.first;
              _filter = 'All';
            }),
          ),
        ),
        const SizedBox(height: 12),
        StaffSearchField(
          hint: 'Search question text',
          onChanged: (v) => setState(() => _query = v.toLowerCase()),
        ),
        const SizedBox(height: 12),
        FilterChips(
          options: filters,
          selected: _filter,
          onSelect: (v) => setState(() => _filter = v),
        ),
        const SizedBox(height: 12),
        _coding ? _codingList() : _aptitudeList(),
      ],
    );
  }

  Widget _aptitudeList() => FutureBuilder<List<AptitudeQuestion>>(
    future: QuestionBank.instance.allAptitude(),
    builder: (context, snap) {
      if (!snap.hasData) {
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      }
      final list = snap.data!.where((q) {
        final catOk = _filter == 'All' || _shortCat[q.category] == _filter;
        return catOk &&
            (_query.isEmpty ||
                q.text.toLowerCase().contains(_query) ||
                q.topic.toLowerCase().contains(_query));
      }).toList();
      return _ListCard(
        count: list.length,
        children: [
          for (final q in list)
            _QuestionRow(
              title: q.text,
              meta:
                  '${_shortCat[q.category] ?? q.category} · ${q.topic} · ${q.difficulty}',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => QuestionEditorScreen(aptitude: q),
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _codingList() => FutureBuilder<List<CodingQuestion>>(
    future: QuestionBank.instance.allCoding(),
    builder: (context, snap) {
      if (!snap.hasData) {
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      }
      final list = snap.data!.where((q) {
        final modeOk = _filter == 'All' || q.mode.label == _filter;
        final text = q.isArrange ? q.blocks.join(' ') : q.code;
        return modeOk &&
            (_query.isEmpty ||
                text.toLowerCase().contains(_query) ||
                q.prompt.toLowerCase().contains(_query));
      }).toList();
      return _ListCard(
        count: list.length,
        children: [
          for (final q in list)
            _QuestionRow(
              title: (q.isArrange ? q.blocks.first : q.code.split('\n').first),
              mono: true,
              meta:
                  '${q.mode.label} · ${q.language} · ${q.topic} · ${q.difficulty}',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      QuestionEditorScreen(coding: true, codingQuestion: q),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _ListCard extends StatelessWidget {
  final int count;
  final List<Widget> children;
  const _ListCard({required this.count, required this.children});

  @override
  Widget build(BuildContext context) {
    if (count == 0) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No questions',
        message: 'Try another filter or add one.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$count questions',
          style: GoogleFonts.inter(
            fontSize: 13,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        StaffCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: AppColors.border),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _QuestionRow extends StatelessWidget {
  final String title;
  final String meta;
  final bool mono;
  final VoidCallback onTap;
  const _QuestionRow({
    required this.title,
    required this.meta,
    required this.onTap,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: (mono ? GoogleFonts.firaCode() : GoogleFonts.inter())
                      .copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        fontFamilyFallback: mono ? const ['monospace'] : null,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  meta,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    ),
  );
}
