import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/quiz_scaffold.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/question_bank.dart';
import '../models/questions.dart';
import '../models/user_data.dart';
import '../state/app_state.dart';
import 'coding_result_screen.dart';

/// One screen for all four coding practice modes.
class CodingQuizScreen extends StatefulWidget {
  final CodingMode mode;
  final String language;
  final String difficulty;
  final int minutes;
  final int questionCount;

  /// Optional fixed questions (used by tests); otherwise loaded from the bank.
  final List<CodingQuestion>? questions;

  const CodingQuizScreen({
    super.key,
    required this.mode,
    this.language = 'Python',
    this.difficulty = 'Easy',
    this.minutes = 10,
    this.questionCount = 10,
    this.questions,
  });

  @override
  State<CodingQuizScreen> createState() => _CodingQuizScreenState();
}

class _CodingQuizScreenState extends State<CodingQuizScreen>
    with QuizCountdown {
  List<CodingQuestion>? _questions;
  int _current = 0;
  int _correct = 0;
  int _answered = 0;

  int? _selected; // MCQ modes
  List<String> _order = []; // arrange mode
  bool _checked = false;
  bool _lastCorrect = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final qs =
        widget.questions ??
        await QuestionBank.instance.coding(
          mode: widget.mode,
          language: widget.language,
          difficulty: widget.difficulty,
          count: widget.questionCount,
        );
    if (!mounted) return;
    setState(() => _questions = qs);
    if (qs.isNotEmpty) {
      _prepare();
      startCountdown(widget.minutes * 60, _finish);
    }
  }

  CodingQuestion get _q => _questions![_current];

  void _prepare() {
    _selected = null;
    _checked = false;
    if (_q.isArrange) {
      _order = List.of(_q.blocks);
      // Shuffle until the starting order differs from the answer.
      for (var i = 0; i < 10 && _listEquals(_order, _q.blocks); i++) {
        _order.shuffle();
      }
    }
  }

  static bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool get _canSubmit => _q.isArrange || _selected != null;

  void _check() {
    final ok = _q.isArrange
        ? _listEquals(_order, _q.blocks)
        : _selected == _q.correct;
    setState(() {
      _checked = true;
      _lastCorrect = ok;
      _answered++;
      if (ok) _correct++;
    });
  }

  void _next() {
    if (_current < _questions!.length - 1) {
      setState(() {
        _current++;
        _prepare();
      });
    } else {
      _finish();
    }
  }

  Future<void> _finish() async {
    stopCountdown();
    final total = _questions!.length;
    final attempt = QuizAttempt(
      kind: AttemptKind.coding,
      title: widget.mode.label,
      detail: '${widget.language} · ${widget.difficulty}',
      correct: _correct,
      total: total,
      answered: _answered,
      seconds: secondsUsed,
      date: DateTime.now(),
      topics: {
        'Coding: ${widget.mode.label}': [_correct, total],
      },
    );
    await context.read<AppState>().addAttempt(attempt);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => CodingResultScreen(
          type: widget.mode.label,
          correct: _correct,
          total: total,
          onPracticeAgain: () => CodingQuizScreen(
            mode: widget.mode,
            language: widget.language,
            difficulty: widget.difficulty,
            minutes: widget.minutes,
            questionCount: widget.questionCount,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final qs = _questions;
    if (qs == null) return const QuizLoading();
    if (qs.isEmpty) {
      return const QuizLoading(
        message: 'No questions available for this mode yet.',
      );
    }

    return QuizScaffold(
      title: widget.mode.label,
      timeText: timeText,
      current: _current,
      total: qs.length,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _q.prompt,
            style: GoogleFonts.inter(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          if (_q.isArrange) ..._arrangeBody() else ..._mcqBody(),
          if (_checked) ...[
            const SizedBox(height: 12),
            ExplanationCard(correct: _lastCorrect, text: _q.explanation),
          ],
        ],
      ),
      bottom: SizedBox(
        width: double.infinity,
        child: PrimaryButton(
          label: !_checked
              ? 'Submit Answer'
              : (_current < qs.length - 1 ? 'Next Question' : 'See Result'),
          icon: _checked ? Icons.arrow_forward_rounded : null,
          onTap: !_canSubmit ? null : (_checked ? _next : _check),
        ),
      ),
    );
  }

  List<Widget> _mcqBody() {
    return [
      CodeBlock(
        code: _q.code,
        language: _q.language.toUpperCase(),
        showLineNumbers: widget.mode == CodingMode.debugging,
      ),
      const SizedBox(height: 16),
      for (var i = 0; i < _q.options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: McqOption(
            letter: String.fromCharCode(65 + i),
            text: _q.options[i],
            state: _optionState(i),
            onTap: () {
              if (!_checked) setState(() => _selected = i);
            },
          ),
        ),
    ];
  }

  OptionState _optionState(int i) {
    if (!_checked) {
      return _selected == i ? OptionState.selected : OptionState.normal;
    }
    if (i == _q.correct) return OptionState.correct;
    if (i == _selected) return OptionState.wrong;
    return OptionState.normal;
  }

  List<Widget> _arrangeBody() {
    return [
      Row(
        children: [
          const Icon(
            Icons.touch_app_outlined,
            size: 16,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _checked
                  ? 'Correct order shown below'
                  : 'Long-press and drag a block to move it',
              style: GoogleFonts.inter(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      if (!_checked)
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: _order.length,
          onReorderItem: (oldIndex, newIndex) => setState(() {
            _order.insert(newIndex, _order.removeAt(oldIndex));
          }),
          itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
            key: ValueKey('${_q.blocks.indexOf(_order[i])}-${_order[i]}'),
            index: i,
            child: _CodeTile(
              number: i + 1,
              code: _order[i],
              trailing: ReorderableDragStartListener(
                index: i,
                child: const Icon(
                  Icons.drag_indicator_rounded,
                  color: AppColors.textMuted,
                  size: 22,
                ),
              ),
            ),
          ),
        )
      else
        for (var i = 0; i < _q.blocks.length; i++)
          _CodeTile(
            number: i + 1,
            code: _q.blocks[i],
            highlight: _order[i] == _q.blocks[i]
                ? AppColors.success
                : AppColors.error,
          ),
    ];
  }
}

class _CodeTile extends StatelessWidget {
  final int number;
  final String code;
  final Widget? trailing;
  final Color? highlight;
  const _CodeTile({
    required this.number,
    required this.code,
    this.trailing,
    this.highlight,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlight ?? AppColors.border,
          width: highlight == null ? 1 : 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              '$number',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              code,
              style: GoogleFonts.robotoMono(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
