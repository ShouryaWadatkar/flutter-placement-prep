import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../core/quiz_scaffold.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/question_bank.dart';
import '../models/questions.dart';
import '../models/test_session.dart';
import '../models/user_data.dart';
import '../state/app_state.dart';
import 'test_result_screen.dart';

class TestQuestionScreen extends StatefulWidget {
  /// Null means a mixed test across all categories.
  final String? category;
  final String difficulty;
  final int totalQuestions;
  final int timeMinutes;

  /// Optional fixed questions (used by tests); otherwise loaded from the bank.
  final List<AptitudeQuestion>? questions;

  /// A saved test to continue from where the student stopped.
  final TestSession? resume;

  const TestQuestionScreen({
    super.key,
    this.category,
    this.difficulty = 'Easy',
    this.totalQuestions = 20,
    this.timeMinutes = 20,
    this.questions,
    this.resume,
  });

  /// Continues a saved test.
  factory TestQuestionScreen.resume(TestSession s, {Key? key}) =>
      TestQuestionScreen(
        key: key,
        category: s.category,
        difficulty: s.difficulty,
        totalQuestions: s.questions.length,
        timeMinutes: s.timeMinutes,
        resume: s,
      );

  @override
  State<TestQuestionScreen> createState() => _TestQuestionScreenState();
}

class _TestQuestionScreenState extends State<TestQuestionScreen>
    with QuizCountdown, WidgetsBindingObserver {
  List<AptitudeQuestion>? _questions;
  int _current = 0;
  final Map<int, int> _answers = {};
  final Set<int> _flagged = {};
  bool _submitting = false;

  String get _title => widget.category ?? 'Mixed Aptitude Test';

  late final AppState _app;

  @override
  void initState() {
    super.initState();
    _app = context.read<AppState>();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Leaving on purpose (the "Leave quiz?" dialog) drops the saved test.
    if (!_submitting) _app.clearTestSession();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _persist();
  }

  Future<void> _load() async {
    final saved = widget.resume;
    final qs =
        saved?.questions ??
        widget.questions ??
        await QuestionBank.instance.aptitude(
          category: widget.category,
          difficulty: widget.difficulty,
          count: widget.totalQuestions,
        );
    if (!mounted) return;
    setState(() {
      _questions = qs;
      if (saved != null) {
        _answers.addAll(saved.answers);
        _flagged.addAll(saved.flagged);
        _current = saved.current.clamp(0, qs.length - 1);
      }
    });
    if (qs.isNotEmpty) {
      startCountdown(
        widget.timeMinutes * 60,
        _submit,
        remaining: saved?.secondsLeft,
        onTick: () {
          if (secondsLeft % 10 == 0) _persist();
        },
      );
      _persist();
    }
  }

  /// Saves the test so far on the device.
  void _persist() {
    final qs = _questions;
    if (qs == null || qs.isEmpty || _submitting) return;
    _app.saveTestSession(
      TestSession(
        category: widget.category,
        difficulty: widget.difficulty,
        timeMinutes: widget.timeMinutes,
        questions: qs,
        answers: Map.of(_answers),
        flagged: Set.of(_flagged),
        current: _current,
        secondsLeft: secondsLeft,
        savedAt: DateTime.now(),
      ),
    );
  }

  void _update(VoidCallback change) {
    setState(change);
    _persist();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    _submitting = true;
    stopCountdown();
    await _app.clearTestSession();
    final qs = _questions!;
    var correct = 0;
    final topics = <String, List<int>>{};
    for (var i = 0; i < qs.length; i++) {
      final ok = _answers[i] == qs[i].correct;
      if (ok) correct++;
      final t = topics.putIfAbsent(
        '${qs[i].category}: ${qs[i].topic}',
        () => [0, 0],
      );
      if (ok) t[0]++;
      t[1]++;
    }
    final attempt = QuizAttempt(
      kind: AttemptKind.test,
      title: _title,
      detail: widget.difficulty,
      correct: correct,
      total: qs.length,
      answered: _answers.length,
      seconds: secondsUsed,
      date: DateTime.now(),
      topics: topics,
    );
    await _app.addAttempt(attempt);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => TestResultScreen(
          attempt: attempt,
          questions: qs,
          answers: Map.of(_answers),
        ),
      ),
    );
  }

  Future<void> _confirmSubmit() async {
    final unanswered = _questions!.length - _answers.length;
    if (unanswered > 0 || _flagged.isNotEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            'Submit test?',
            style: GoogleFonts.inter(fontWeight: FontWeight.w700),
          ),
          content: Text(
            [
              if (unanswered > 0)
                '$unanswered question${unanswered == 1 ? '' : 's'} unanswered.',
              if (_flagged.isNotEmpty) '${_flagged.length} marked for review.',
            ].join(' '),
            style: GoogleFonts.inter(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep going'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: const Text('Submit'),
            ),
          ],
        ),
      );
      if (go != true) return;
    }
    await _submit();
  }

  void _toggleFlag() => _update(
    () => _flagged.contains(_current)
        ? _flagged.remove(_current)
        : _flagged.add(_current),
  );

  @override
  Widget build(BuildContext context) {
    final qs = _questions;
    if (qs == null) return const QuizLoading();
    if (qs.isEmpty) {
      return const QuizLoading(
        message: 'No questions available for this test yet.',
      );
    }

    final q = qs[_current];
    final isLast = _current == qs.length - 1;
    return QuizScaffold(
      title: _title,
      timeText: timeText,
      current: _current,
      total: qs.length,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PillChip(label: q.topic),
                const SizedBox(height: 12),
                Text(
                  q.text,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < q.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: McqOption(
                letter: String.fromCharCode(65 + i),
                text: q.options[i],
                state: _answers[_current] == i
                    ? OptionState.selected
                    : OptionState.normal,
                onTap: () => _update(() => _answers[_current] = i),
              ),
            ),
        ],
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Checkbox(
                value: _flagged.contains(_current),
                onChanged: (_) => _toggleFlag(),
                activeColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              GestureDetector(
                onTap: _toggleFlag,
                child: Text(
                  'Mark for review',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _current > 0
                      ? () => _update(() => _current--)
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded, size: 18),
                  label: Text(
                    'Previous',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isLast
                      ? _confirmSubmit
                      : () => _update(() => _current++),
                  icon: Icon(
                    isLast ? Icons.check_rounded : Icons.chevron_right_rounded,
                    size: 18,
                  ),
                  label: Text(
                    isLast ? 'Submit' : 'Next',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  iconAlignment: IconAlignment.end,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
