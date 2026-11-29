import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/interview_bank.dart';
import '../models/interview.dart';
import '../models/user_data.dart';
import '../state/app_state.dart';
import 'interview_result_screen.dart';

/// Mock interview: the AI interviewer reads each question aloud, the student
/// answers by voice (or by typing), and each answer gets instant feedback.
class InterviewQuestionScreen extends StatefulWidget {
  final String role;
  final bool technical;
  final bool systemDesign;
  final bool strict;
  final int minutes;

  /// Optional fixed questions (used by tests); otherwise picked from the bank.
  final List<InterviewQuestion>? questions;

  const InterviewQuestionScreen({
    super.key,
    this.role = 'Software Engineer',
    this.technical = true,
    this.systemDesign = false,
    this.strict = false,
    this.minutes = 10,
    this.questions,
  });

  @override
  State<InterviewQuestionScreen> createState() =>
      _InterviewQuestionScreenState();
}

class _InterviewQuestionScreenState extends State<InterviewQuestionScreen> {
  final _speech = SpeechToText();
  final _tts = FlutterTts();
  final _typed = TextEditingController();

  List<InterviewQuestion>? _questions;
  final List<AnswerFeedback> _feedback = [];
  int _current = 0;

  bool _speechReady = false;
  bool _typing = false;
  bool _listening = false;
  String _committed = ''; // finished listening sessions
  String _partial = ''; // the session in progress
  DateTime? _answerStart;

  AnswerFeedback? _answered; // feedback for the current question once submitted

  Timer? _timer;
  late int _seconds = _perQuestion;
  int get _perQuestion => widget.strict ? 60 : 120;

  String get _transcript =>
      _typing ? _typed.text : '$_committed $_partial'.trim();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final qs =
        widget.questions ??
        await InterviewBank.instance.pick(
          role: widget.role,
          technical: widget.technical,
          systemDesign: widget.systemDesign,
          count: InterviewBank.questionsFor(widget.minutes),
        );
    try {
      // Don't keep the student waiting if the speech service never answers.
      _speechReady = await _speech
          .initialize(onStatus: _onStatus, onError: (_) => _onStatus('done'))
          .timeout(const Duration(seconds: 4), onTimeout: () => false);
    } catch (_) {
      _speechReady =
          false; // no speech plugin (tests, desktop) or no permission
    }
    try {
      await _tts.setSpeechRate(0.48).timeout(const Duration(seconds: 2));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _questions = qs;
      _typing = !_speechReady;
    });
    if (qs.isNotEmpty) _startQuestion();
  }

  InterviewQuestion get _q => _questions![_current];

  void _startQuestion() {
    _committed = '';
    _partial = '';
    _typed.clear();
    _answered = null;
    _answerStart = DateTime.now();
    _seconds = _perQuestion;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_seconds <= 1) {
        t.cancel();
        _submit();
      } else {
        setState(() => _seconds--);
      }
    });
    _speak(_q.question);
  }

  Future<void> _speak(String text) async {
    try {
      await _tts.stop().timeout(const Duration(seconds: 2));
      await _tts.speak(text).timeout(const Duration(seconds: 2));
    } catch (_) {}
  }

  void _onStatus(String status) {
    if (!mounted) return;
    if (status == 'done' || status == 'notListening') {
      setState(() {
        _committed = '$_committed $_partial'.trim();
        _partial = '';
        _listening = false;
      });
    }
  }

  Future<void> _toggleMic() async {
    HapticFeedback.selectionClick();
    if (!_speechReady) {
      setState(() => _typing = true);
      return;
    }
    if (_listening) {
      await _speech.stop();
      _onStatus('done');
      return;
    }
    try {
      await _tts.stop().timeout(const Duration(seconds: 2));
    } catch (_) {}
    setState(() => _listening = true);
    await _speech.listen(
      onResult: (r) => setState(() => _partial = r.recognizedWords),
      listenOptions: SpeechListenOptions(
        listenFor: Duration(seconds: _perQuestion),
        pauseFor: const Duration(seconds: 6),
        partialResults: true,
        listenMode: ListenMode.dictation,
      ),
    );
  }

  Future<void> _submit() async {
    if (_answered != null || _questions == null) return;
    _timer?.cancel();
    if (_listening) {
      await _speech.stop();
      _onStatus('done');
    }
    final fb = InterviewScorer.score(
      _q,
      _transcript,
      duration: DateTime.now().difference(_answerStart ?? DateTime.now()),
      spoken: !_typing,
    );
    if (!mounted) return;
    setState(() => _answered = fb);
    if (_feedback.length > _current) {
      _feedback[_current] = fb;
    } else {
      _feedback.add(fb);
    }
  }

  void _skip() {
    _typed.clear();
    _committed = '';
    _partial = '';
    _submit().then((_) => _next());
  }

  Future<void> _next() async {
    try {
      await _tts.stop().timeout(const Duration(seconds: 2));
    } catch (_) {}
    if (_current < _questions!.length - 1) {
      setState(() => _current++);
      _startQuestion();
      return;
    }
    final summary = InterviewSummary(List.of(_feedback));
    final answered = _feedback.where((f) => !f.skipped).length;
    if (!mounted) return;
    await context.read<AppState>().addAttempt(
      QuizAttempt(
        kind: AttemptKind.interview,
        title: widget.systemDesign
            ? 'System Design Interview'
            : widget.technical
            ? 'Technical Interview'
            : 'HR Interview',
        detail: widget.systemDesign
            ? 'System Design'
            : widget.technical
            ? widget.role
            : 'HR / Behavioral',
        correct: summary.overall,
        total: 100,
        answered: answered,
        seconds: _feedback.fold(0, (s, f) => s + f.duration.inSeconds),
        date: DateTime.now(),
      ),
    );
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => InterviewResultScreen(
          summary: summary,
          technical: widget.technical || widget.systemDesign,
          role: widget.role,
        ),
      ),
    );
  }

  void _practiceAgain() {
    setState(() {
      _answered = null;
      _committed = '';
      _partial = '';
      _typed.clear();
    });
    _answerStart = DateTime.now();
    _seconds = _perQuestion;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_seconds <= 1) {
        t.cancel();
        _submit();
      } else {
        setState(() => _seconds--);
      }
    });
  }

  Future<void> _leave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Leave interview?',
          style: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
        content: const Text('This practice session will not be saved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _typed.dispose();
    try {
      _speech.stop();
      _tts.stop();
    } catch (_) {}
    super.dispose();
  }

  String get _timeStr =>
      '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final qs = _questions;
    if (qs == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
      );
    }
    if (_answered != null) {
      return _AnsweredView(
        feedback: _answered!,
        current: _current,
        total: qs.length,
        onBack: _leave,
        onNext: _next,
        onRepeat: _practiceAgain,
        onListenModel: () => _speak(_q.modelAnswer),
        onPlayAnswer: () => _speak(
          _answered!.transcript.isEmpty
              ? 'No answer was recorded.'
              : _answered!.transcript,
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            children: [
              _TopBar(onBack: _leave, time: _timeStr),
              _Progress(current: _current, total: qs.length),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // AI question card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.volume_up_rounded,
                                      color: AppColors.primary,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'AI Interviewer',
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                GestureDetector(
                                  onTap: () => _speak(_q.question),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.replay_rounded,
                                        size: 14,
                                        color: AppColors.textMuted,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Replay Audio',
                                        style: GoogleFonts.inter(
                                          fontSize: 12,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _q.question,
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

                      // Listening status
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: _listening
                                      ? AppColors.primary
                                      : AppColors.textMuted,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _typing
                                    ? 'Type your answer below'
                                    : (_listening
                                          ? 'Listening to your answer...'
                                          : 'Tap the mic to answer'),
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: _listening || _typing
                                      ? AppColors.primary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          GestureDetector(
                            onTap: _speechReady
                                ? () => setState(() => _typing = !_typing)
                                : null,
                            child: Text(
                              _typing
                                  ? (_speechReady
                                        ? 'Use voice instead'
                                        : 'Voice not available')
                                  : 'Type instead',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _speechReady
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Transcript (or text box when typing)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _typing
                                ? AppColors.primary.withAlpha(90)
                                : AppColors.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _typing
                                      ? Icons.keyboard_outlined
                                      : Icons.subtitles_outlined,
                                  size: 14,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _typing
                                      ? 'YOUR TYPED ANSWER'
                                      : 'LIVE SPEECH-TO-TEXT TRANSCRIPT',
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textMuted,
                                    letterSpacing: 0.08,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (_typing)
                              TextField(
                                controller: _typed,
                                minLines: 4,
                                maxLines: 10,
                                onChanged: (_) => setState(() {}),
                                style: GoogleFonts.inter(
                                  fontSize: 14,
                                  color: AppColors.textPrimary,
                                  height: 1.5,
                                ),
                                decoration: const InputDecoration(
                                  hintText:
                                      'Answer as you would in the interview…',
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              )
                            else
                              Text(
                                _transcript.isEmpty
                                    ? 'Your words will appear here as you speak.'
                                    : '"$_transcript"',
                                style: GoogleFonts.inter(
                                  fontSize: 13,
                                  fontStyle: FontStyle.italic,
                                  color: _transcript.isEmpty
                                      ? AppColors.textMuted
                                      : AppColors.textPrimary,
                                  height: 1.6,
                                ),
                              ),
                            if (!_typing && _listening) ...[
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Transcribing live',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Waveform + mic
                      if (!_typing) ...[
                        Opacity(
                          opacity: _listening ? 1 : 0.35,
                          child: const WaveformWidget(),
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: GestureDetector(
                            onTap: _toggleMic,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 70,
                              height: 70,
                              decoration: BoxDecoration(
                                color: _listening
                                    ? AppColors.primary
                                    : AppColors.textMuted,
                                shape: BoxShape.circle,
                                boxShadow: _listening
                                    ? [
                                        BoxShadow(
                                          color: AppColors.primary.withAlpha(
                                            80,
                                          ),
                                          blurRadius: 20,
                                          spreadRadius: 4,
                                        ),
                                      ]
                                    : [],
                              ),
                              child: Icon(
                                _listening
                                    ? Icons.mic_rounded
                                    : Icons.mic_none_rounded,
                                color: Colors.white,
                                size: 30,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            _listening
                                ? 'Tap mic to pause recording'
                                : 'Tap mic to start speaking',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Column(
                  children: [
                    PrimaryButton(
                      label: _typing
                          ? '✓  Submit Answer'
                          : '✓  Done Speaking & Submit',
                      onTap: _transcript.trim().isEmpty ? null : _submit,
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: _skip,
                      child: Text(
                        'Skip Question',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final VoidCallback onBack;
  final String? time;
  const _TopBar({required this.onBack, this.time});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    child: Row(
      children: [
        GestureDetector(
          onTap: onBack,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              size: 18,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'AI VOICE INTERVIEW',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: 0.05,
            ),
          ),
        ),
        if (time != null) TimerBadge(time: time!),
      ],
    ),
  );
}

class _Progress extends StatelessWidget {
  final int current, total;
  const _Progress({required this.current, required this.total});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Question ${current + 1} of $total',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            Text(
              '${((current + 1) / total * 100).round()}%',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        AppProgressBar(value: (current + 1) / total),
      ],
    ),
  );
}

class _AnsweredView extends StatelessWidget {
  final AnswerFeedback feedback;
  final int current, total;
  final VoidCallback onBack, onNext, onRepeat, onListenModel, onPlayAnswer;

  const _AnsweredView({
    required this.feedback,
    required this.current,
    required this.total,
    required this.onBack,
    required this.onNext,
    required this.onRepeat,
    required this.onListenModel,
    required this.onPlayAnswer,
  });

  Color _good(bool ok) => ok ? AppColors.success : AppColors.warning;

  @override
  Widget build(BuildContext context) {
    final f = feedback;
    final q = f.question;
    final secs = f.duration.inSeconds;
    final overallColor = f.score >= 50 ? AppColors.success : AppColors.warning;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(onBack: onBack),
            _Progress(current: current, total: total),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      q.question,
                      style: GoogleFonts.inter(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Recorded answer
                    Text(
                      f.spoken ? 'YOUR SPOKEN RESPONSE' : 'YOUR TYPED RESPONSE',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textMuted,
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: onPlayAnswer,
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppProgressBar(
                            value: f.skipped ? 0 : 1,
                            height: 4,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${(secs ~/ 60).toString().padLeft(2, '0')}:${(secs % 60).toString().padLeft(2, '0')}',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        PillChip(
                          label: f.skipped
                              ? 'Skipped'
                              : (f.spoken ? '🎙️ Recorded' : '⌨️ Typed'),
                          bg: f.skipped
                              ? AppColors.warningLight
                              : AppColors.successLight,
                          fg: f.skipped ? AppColors.warning : AppColors.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      f.skipped ? 'No answer given.' : '"${f.transcript}"',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontStyle: FontStyle.italic,
                        color: AppColors.textPrimary,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Delivery metrics + key points
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.person_rounded,
                                    size: 16,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'DELIVERY METRICS',
                                    style: GoogleFonts.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                      letterSpacing: 0.06,
                                    ),
                                  ),
                                ],
                              ),
                              PillChip(
                                label: '${f.score}/100 · ${f.overallLabel}',
                                bg: overallColor.withAlpha(30),
                                fg: overallColor,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _MetricCol(
                                label: 'Clarity',
                                value: f.skipped
                                    ? '—'
                                    : '${(f.clarity * 100).round()}%',
                                sub: f.skipped ? '—' : f.clarityLabel,
                                color: _good(f.clarity >= 0.65),
                              ),
                              _MetricCol(
                                label: 'Pace',
                                value: f.wpm == null ? '—' : '${f.wpm} wpm',
                                sub: f.paceLabel,
                                color: _good(
                                  f.paceLabel == 'Optimal' ||
                                      f.paceLabel == 'Typed',
                                ),
                              ),
                              _MetricCol(
                                label: 'Confidence',
                                value: f.confidence,
                                sub: '${f.words} words',
                                color: _good(f.confidence != 'Low'),
                              ),
                            ],
                          ),
                          const Divider(height: 28, color: AppColors.border),
                          Text(
                            'KEY POINTS COVERED · ${f.covered.length}/${q.keyPoints.length}',
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textMuted,
                              letterSpacing: 0.06,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var i = 0; i < q.keyPoints.length; i++)
                                _PointChip(
                                  name: f.pointName(i),
                                  covered: f.covered.contains(i),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Model answer
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.lightbulb_outline_rounded,
                                    size: 16,
                                    color: AppColors.textPrimary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Model Answer',
                                    style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                              GestureDetector(
                                onTap: onListenModel,
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.volume_up_outlined,
                                      size: 14,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Listen to AI',
                                      style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            q.modelAnswer,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                              height: 1.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                children: [
                  PrimaryButton(
                    label: current < total - 1
                        ? 'Next Question →'
                        : 'See Results →',
                    onTap: onNext,
                  ),
                  const SizedBox(height: 10),
                  OutlineButton2(
                    label: '🎙️  Practice Speaking Again',
                    onTap: onRepeat,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PointChip extends StatelessWidget {
  final String name;
  final bool covered;
  const _PointChip({required this.name, required this.covered});

  @override
  Widget build(BuildContext context) {
    final c = covered ? AppColors.success : AppColors.textMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: covered ? AppColors.successLight : AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withAlpha(80)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            covered ? Icons.check_rounded : Icons.remove_rounded,
            size: 14,
            color: c,
          ),
          const SizedBox(width: 4),
          Text(
            name,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: covered ? AppColors.success : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCol extends StatelessWidget {
  final String label, value, sub;
  final Color color;
  const _MetricCol({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        label,
        style: GoogleFonts.inter(fontSize: 11, color: AppColors.textSecondary),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: GoogleFonts.inter(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
      Text(sub, style: GoogleFonts.inter(fontSize: 11, color: color)),
    ],
  );
}
