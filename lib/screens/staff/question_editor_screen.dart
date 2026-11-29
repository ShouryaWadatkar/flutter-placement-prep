import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/questions.dart';
import '../../state/campus_store.dart';
import 'staff_widgets.dart';

/// Add or edit one aptitude or coding question.
class QuestionEditorScreen extends StatefulWidget {
  final bool coding;
  final AptitudeQuestion? aptitude;
  final CodingQuestion? codingQuestion;

  const QuestionEditorScreen({
    super.key,
    this.coding = false,
    this.aptitude,
    this.codingQuestion,
  });

  bool get isNew => aptitude == null && codingQuestion == null;

  @override
  State<QuestionEditorScreen> createState() => _QuestionEditorScreenState();
}

class _QuestionEditorScreenState extends State<QuestionEditorScreen> {
  static const _categories = [
    'Quantitative Aptitude',
    'Logical Reasoning',
    'Verbal Ability',
    'Technical',
  ];
  static const _languages = ['Python', 'Java', 'C++', 'C#'];
  static const _difficulties = ['Easy', 'Medium', 'Hard'];

  late final _a = widget.aptitude;
  late final _c = widget.codingQuestion;

  late String _category = _a?.category ?? _categories.first;
  late CodingMode _mode = _c?.mode ?? CodingMode.outputPrediction;
  late String _language = _c?.language ?? 'Python';
  late String _difficulty = _a?.difficulty ?? _c?.difficulty ?? 'Easy';
  late int _correct =
      _a?.correct ?? (_c != null && _c.correct >= 0 ? _c.correct : 0);

  late final _topic = TextEditingController(text: _a?.topic ?? _c?.topic ?? '');
  late final _text = TextEditingController(text: _a?.text ?? _c?.prompt ?? '');
  late final _code = TextEditingController(
    text: _c == null ? '' : (_c.isArrange ? _c.blocks.join('\n') : _c.code),
  );
  late final _explanation = TextEditingController(
    text: _a?.explanation ?? _c?.explanation ?? '',
  );
  late final List<TextEditingController> _options = List.generate(4, (i) {
    final opts = _a?.options ?? _c?.options ?? const <String>[];
    return TextEditingController(text: i < opts.length ? opts[i] : '');
  });
  String? _error;

  bool get _arrange => widget.coding && _mode == CodingMode.arrangeCode;

  @override
  void dispose() {
    for (final c in [_topic, _text, _code, _explanation, ..._options]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validate() {
    if (_text.text.trim().isEmpty) {
      return widget.coding ? 'Write the prompt.' : 'Write the question.';
    }
    if (_topic.text.trim().isEmpty) {
      return 'Add a topic, e.g. Loops or Percentages.';
    }
    if (_arrange) {
      final lines = _code.text
          .split('\n')
          .where((l) => l.trim().isNotEmpty)
          .toList();
      if (lines.length < 3) return 'Arrange questions need at least 3 lines.';
      if (lines.toSet().length != lines.length) {
        return 'Each line must be different, or the order is ambiguous.';
      }
      return null;
    }
    if (widget.coding && _code.text.trim().isEmpty) {
      return 'Add the code snippet.';
    }
    if (widget.coding &&
        _mode == CodingMode.completeCode &&
        !_code.text.contains('___')) {
      return 'Mark the blank in the code with ___ (three underscores).';
    }
    final opts = _options.map((o) => o.text.trim()).toList();
    if (opts.any((o) => o.isEmpty)) return 'Fill in all four options.';
    if (opts.toSet().length != 4) return 'Options must all be different.';
    return null;
  }

  Future<void> _save() async {
    final err = _validate();
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final store = context.read<CampusStore>();
    final opts = _options.map((o) => o.text.trim()).toList();
    if (widget.coding) {
      await store.saveCoding(
        CodingQuestion(
          id: _c?.id ?? CampusStore.newId('custom-code'),
          topic: _topic.text.trim(),
          mode: _mode,
          language: _language,
          difficulty: _difficulty,
          prompt: _text.text.trim(),
          code: _arrange ? '' : _code.text.trimRight(),
          options: _arrange ? const [] : opts,
          correct: _arrange ? -1 : _correct,
          blocks: _arrange
              ? _code.text
                    .split('\n')
                    .where((l) => l.trim().isNotEmpty)
                    .toList()
              : const [],
          explanation: _explanation.text.trim(),
        ),
      );
    } else {
      await store.saveAptitude(
        AptitudeQuestion(
          id: _a?.id ?? CampusStore.newId('custom-apt'),
          category: _category,
          topic: _topic.text.trim(),
          difficulty: _difficulty,
          text: _text.text.trim(),
          options: opts,
          correct: _correct,
          explanation: _explanation.text.trim(),
        ),
      );
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Question saved')));
    Navigator.pop(context);
  }

  Future<void> _delete() async {
    final id = _a?.id ?? _c?.id;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this question?'),
        content: const Text('It will no longer appear in quizzes.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await context.read<CampusStore>().deleteQuestion(id);
    if (mounted) Navigator.pop(context);
  }

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 16),
    child: Text(
      t,
      style: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.textPrimary,
      ),
    ),
  );

  Widget _dropdown<T>(
    T value,
    List<T> items,
    String Function(T) label,
    ValueChanged<T> onChanged,
  ) => DropdownButtonFormField<T>(
    initialValue: value,
    isExpanded: true,
    items: [
      for (final i in items) DropdownMenuItem(value: i, child: Text(label(i))),
    ],
    onChanged: (v) => v == null ? null : onChanged(v),
  );

  @override
  Widget build(BuildContext context) {
    final mono = GoogleFonts.firaCode(
      fontSize: 14,
    ).copyWith(fontFamilyFallback: const ['monospace']);
    return StaffPage(
      title: widget.isNew ? 'New question' : 'Edit question',
      showBack: true,
      trailing: widget.isNew
          ? null
          : IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.error,
              ),
              onPressed: _delete,
            ),
      children: [
        if (widget.coding) ...[
          _label('Mode'),
          _dropdown(
            _mode,
            CodingMode.values,
            (m) => m.label,
            (v) => setState(() => _mode = v),
          ),
          _label('Language'),
          _dropdown(
            _language,
            _languages,
            (l) => l,
            (v) => setState(() => _language = v),
          ),
        ] else ...[
          _label('Category'),
          _dropdown(
            _category,
            _categories,
            (c) => c,
            (v) => setState(() => _category = v),
          ),
        ],
        _label('Difficulty'),
        SelectChipGroup(
          options: _difficulties,
          selected: _difficulty,
          onSelect: (v) => setState(() => _difficulty = v),
        ),
        const SizedBox(height: 4),
        AppTextField(
          label: 'Topic',
          hint: widget.coding ? 'e.g. Loops' : 'e.g. Percentages',
          controller: _topic,
        ),
        _label(widget.coding ? 'Prompt' : 'Question'),
        TextField(
          controller: _text,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: widget.coding
                ? 'What is the output of this code?'
                : 'Write the question',
          ),
        ),
        if (widget.coding) ...[
          _label(
            _arrange
                ? 'Code lines in the correct order (one per line)'
                : 'Code',
          ),
          TextField(
            controller: _code,
            minLines: 4,
            maxLines: 12,
            style: mono,
            decoration: InputDecoration(
              hintText: _arrange
                  ? 'total = 0\nfor n in [1, 2, 3]:\n    total += n\nprint(total)'
                  : (_mode == CodingMode.completeCode
                        ? 'Use ___ for the blank'
                        : 'x = 5\nprint(x * 2)'),
            ),
          ),
          if (_arrange)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Students get these lines shuffled. Keep indentation with spaces.',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ),
        ],
        if (!_arrange) ...[
          _label('Options (tap the circle to mark the correct one)'),
          for (var i = 0; i < 4; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => setState(() => _correct = i),
                    icon: Icon(
                      _correct == i
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: _correct == i
                          ? AppColors.success
                          : AppColors.textMuted,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _options[i],
                      decoration: InputDecoration(
                        hintText: 'Option ${String.fromCharCode(65 + i)}',
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        _label('Explanation (shown after answering)'),
        TextField(
          controller: _explanation,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'Why is the answer correct?',
          ),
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
          label: widget.isNew ? 'Add question' : 'Save changes',
          onTap: _save,
        ),
        if (!widget.isNew) ...[
          const SizedBox(height: 8),
          Text(
            'Editing a built-in question keeps the change on this device.',
            style: GoogleFonts.inter(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ],
    );
  }
}
