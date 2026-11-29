import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/quiz_scaffold.dart';
import '../core/theme.dart';
import '../data/question_bank.dart';
import '../models/questions.dart';
import '../models/user_data.dart';
import '../state/app_state.dart';
import '../widgets/coding_widgets.dart';
import 'coding_result_screen.dart';

/// One screen for all four coding practice modes, laid out like the Figma
/// Output Prediction / Debugging / Complete the Code / Arrange the Code screens.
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
  // One controller per question, so the outgoing page in the transition keeps its own.
  final List<ScrollController> _scrolls = [ScrollController()];
  ScrollController get _scroll => _scrolls.last;
  List<CodingQuestion>? _questions;
  final List<CodingAnswer> _answers = [];
  int _current = 0;

  int? _selected; // MCQ modes
  List<String> _order = []; // arrange mode
  bool _checked = false;
  bool _lastCorrect = false;
  bool _timeUp = false;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _scrolls) {
      c.dispose();
    }
    super.dispose();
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
      startCountdown(widget.minutes * 60, _onTimeUp);
    }
  }

  CodingQuestion get _q => _questions![_current];

  void _prepare() {
    _selected = null;
    _checked = false;
    if (_q.isArrange) {
      _order = List.of(_q.blocks);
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
    ok ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
    _answers.add(
      CodingAnswer(
        question: _q,
        selected: _q.isArrange ? null : _selected,
        order: _q.isArrange ? List.of(_order) : null,
        correct: ok,
      ),
    );
    setState(() {
      _checked = true;
      _lastCorrect = ok;
    });
    // Bring the explanation into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _next() {
    if (_current < _questions!.length - 1) {
      setState(() {
        _current++;
        _scrolls.add(ScrollController());
        _prepare();
      });
    } else {
      _finish();
    }
  }

  Future<void> _onTimeUp() async {
    if (_finishing) return;
    HapticFeedback.heavyImpact();
    setState(() => _timeUp = true);
    await Future.delayed(const Duration(milliseconds: 1600));
    if (mounted) _finish();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    stopCountdown();
    final qs = _questions!;
    // Questions never reached count as unanswered.
    final answers = [
      ..._answers,
      for (final q in qs.skip(_answers.length))
        CodingAnswer(question: q, correct: false),
    ];
    final correct = answers.where((a) => a.correct).length;
    final answered = answers.where((a) => a.answered).length;
    final topics = <String, List<int>>{};
    for (final a in answers) {
      final t = topics.putIfAbsent('Coding: ${a.question.topic}', () => [0, 0]);
      if (a.correct) t[0]++;
      t[1]++;
    }
    final attempt = QuizAttempt(
      kind: AttemptKind.coding,
      title: widget.mode.label,
      detail: '${widget.language} · ${widget.difficulty}',
      correct: correct,
      total: qs.length,
      answered: answered,
      seconds: secondsUsed,
      date: DateTime.now(),
      topics: topics,
    );
    await context.read<AppState>().addAttempt(attempt);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => CodingResultScreen(
          mode: widget.mode,
          language: widget.language,
          difficulty: widget.difficulty,
          answers: answers,
          timeUp: _timeUp,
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

  Future<void> _back() async {
    if (await confirmQuizExit(context) && mounted) Navigator.pop(context);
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

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_timeUp) _back();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  CodingTopBar(
                    title: _q.isArrange
                        ? 'ARRANGE THE CODE'
                        : widget.mode.label,
                    time: timeText,
                    onBack: _back,
                  ),
                  CodingProgressHeader(current: _current, total: qs.length),
                  const SizedBox(height: 20),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      switchInCurve: Curves.easeOut,
                      // Keep pages pinned to the top (the default centres them).
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: [...previous, ?current],
                      ),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0.04, 0),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: SingleChildScrollView(
                        key: ValueKey(_current),
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                        child: _q.isArrange ? _arrangeBody() : _mcqBody(),
                      ),
                    ),
                  ),
                  _bottom(),
                ],
              ),
            ),
            if (_timeUp) const _TimeUpOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _bottom() {
    final last = _current == _questions!.length - 1;
    if (!_checked) {
      return CodingBottomButton(
        label: _q.isArrange ? 'Check Order' : 'Submit Answer',
        showArrow: _q.isArrange,
        onTap: _canSubmit ? _check : null,
        above: _q.isArrange
            ? const CodingTipCard(
                text:
                    'Each line can only use values created by the lines above it.',
              )
            : null,
      );
    }
    return CodingBottomButton(
      label: last ? 'See Result' : 'Next Question',
      showArrow: true,
      onTap: _next,
    );
  }

  Widget _mcqBody() {
    final q = _q;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          q.prompt,
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        CodeSnippetCard(
          question: q,
          filledBlank: _checked && q.mode == CodingMode.completeCode
              ? q.options[q.correct]
              : null,
        ),
        if (q.mode == CodingMode.debugging) ...[
          const SizedBox(height: 18),
          Text(
            'Identify the issue.',
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
        ] else
          const SizedBox(height: 20),
        for (var i = 0; i < q.options.length; i++)
          CodingOptionTile(
            letter: String.fromCharCode(65 + i),
            text: q.options[i],
            look: _look(i),
            onTap: _checked
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    setState(() => _selected = i);
                  },
          ),
        if (_checked) ...[
          const SizedBox(height: 4),
          CodingFeedbackCard(
            correct: _lastCorrect,
            explanation: q.explanation,
            correctAnswer:
                '${String.fromCharCode(65 + q.correct)}. ${q.options[q.correct]}',
          ),
        ],
      ],
    );
  }

  OptionLook _look(int i) {
    if (!_checked) {
      return _selected == i ? OptionLook.selected : OptionLook.normal;
    }
    if (i == _q.correct) return OptionLook.correct;
    if (i == _selected) return OptionLook.wrong;
    return OptionLook.normal;
  }

  Widget _arrangeBody() {
    final q = _q;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          q.prompt,
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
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
                    ? (_lastCorrect
                          ? 'Review your solved sequence below'
                          : 'Your order — ✓ right place, ✗ wrong place')
                    : 'Drag blocks using the handles to put them in order',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (!_checked)
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: _order.length,
            proxyDecorator: (child, _, anim) => AnimatedBuilder(
              animation: anim,
              builder: (_, c) => Transform.scale(
                scale: 1 + 0.03 * anim.value,
                child: Material(
                  color: Colors.transparent,
                  elevation: 6 * anim.value,
                  borderRadius: BorderRadius.circular(14),
                  child: c,
                ),
              ),
              child: child,
            ),
            onReorderStart: (_) => HapticFeedback.selectionClick(),
            onReorderItem: (oldIndex, newIndex) => setState(() {
              _order.insert(newIndex, _order.removeAt(oldIndex));
            }),
            itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
              key: ValueKey(_order[i]),
              index: i,
              child: ArrangeBlockTile(
                number: i + 1,
                code: _order[i],
                handle: ReorderableDragStartListener(
                  index: i,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.drag_indicator_rounded,
                      color: AppColors.textMuted,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
          )
        else ...[
          for (var i = 0; i < q.blocks.length; i++)
            ArrangeBlockTile(
              number: i + 1,
              code: _order[i],
              correct: _order[i] == q.blocks[i],
            ),
          const SizedBox(height: 8),
          ArrangeResultCard(
            correct: _lastCorrect,
            explanation: q.explanation,
            correctOrder: q.blocks,
          ),
        ],
      ],
    );
  }
}

class _TimeUpOverlay extends StatelessWidget {
  const _TimeUpOverlay();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withAlpha(110),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.85, end: 1),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutBack,
            builder: (_, s, child) => Transform.scale(scale: s, child: child),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 40),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: const BoxDecoration(
                      color: CodingColors.timerBg,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.timer_off_rounded,
                      color: AppColors.primary,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    "Time's Up!",
                    style: GoogleFonts.inter(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Submitting your answers…',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
