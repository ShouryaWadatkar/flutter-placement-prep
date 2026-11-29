import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme.dart';
import '../models/questions.dart';
import '../widgets/coding_widgets.dart';

/// "Quiz Complete" screen from the Coding Quiz Result Figma design.
class CodingResultScreen extends StatelessWidget {
  final CodingMode mode;
  final String language;
  final String difficulty;
  final List<CodingAnswer> answers;
  final bool timeUp;

  /// Builds a fresh quiz with the same settings for "Try Again".
  final Widget Function()? onPracticeAgain;

  const CodingResultScreen({
    super.key,
    required this.mode,
    required this.language,
    required this.difficulty,
    required this.answers,
    this.timeUp = false,
    this.onPracticeAgain,
  });

  int get _total => answers.length;
  int get _correct => answers.where((a) => a.correct).length;
  int get _unanswered => answers.where((a) => !a.answered).length;
  int get _wrong => _total - _correct - _unanswered;
  double get _accuracy => _total == 0 ? 0 : _correct / _total;

  String get _message {
    final p = _accuracy;
    if (timeUp && p < 0.5) return "Time's up! Try a longer timer next round.";
    if (p >= 0.8) return 'Great work! Keep practicing.';
    if (p >= 0.5) return 'Good effort! Review the misses.';
    return 'Keep going — review the explanations.';
  }

  /// Topics of wrong or unanswered questions, most frequent first.
  List<String> get _weakTopics {
    final counts = <String, int>{};
    for (final a in answers.where((a) => !a.correct)) {
      counts[a.question.topic] = (counts[a.question.topic] ?? 0) + 1;
    }
    final list = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return list.take(3).toList();
  }

  void _backToCoding(BuildContext context) =>
      Navigator.popUntil(context, (r) => r.isFirst);

  @override
  Widget build(BuildContext context) {
    final weak = _weakTopics;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => _backToCoding(context),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    timeUp ? "Time's Up!" : 'Quiz Complete',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Score card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: _cardDecoration,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final t in [
                                mode.label,
                                language,
                                difficulty,
                              ])
                                _GreyChip(t),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'TOTAL SCORE',
                                      style: GoogleFonts.inter(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                        color: const Color(0xFF8A7A72),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    _CountUp(
                                      value: _correct,
                                      builder: (v) => Text.rich(
                                        TextSpan(
                                          children: [
                                            TextSpan(
                                              text: '$v',
                                              style: GoogleFonts.inter(
                                                fontSize: 26,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                            TextSpan(
                                              text: ' / $_total',
                                              style: GoogleFonts.inter(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w500,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _message,
                                      style: GoogleFonts.inter(
                                        fontSize: 14,
                                        color: AppColors.primaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              _AccuracyRing(value: _accuracy),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _StatBox(
                          label: 'Correct',
                          value: _correct,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        _StatBox(
                          label: 'Wrong',
                          value: _wrong,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 10),
                        _StatBox(
                          label: 'Unanswered',
                          value: _unanswered,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: CodingColors.tipBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CodingColors.tipBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Explanations were shown after every answer.',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Topics to Improve',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          'Based on quiz errors',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (weak.isEmpty)
                      Text(
                        'No mistakes this round. Try a harder difficulty!',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [for (final t in weak) _TopicChip(t)],
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => showCodingReview(context, answers),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Review Answers',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (onPracticeAgain != null) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (_) => onPracticeAgain!()),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textPrimary,
                          backgroundColor: AppColors.surface,
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          'Try Again',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                  TextButton(
                    onPressed: () => _backToCoding(context),
                    child: Text(
                      'Back to Coding',
                      style: GoogleFonts.inter(
                        fontSize: 15,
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
    );
  }
}

final _cardDecoration = BoxDecoration(
  color: AppColors.surface,
  borderRadius: BorderRadius.circular(16),
  border: Border.all(color: AppColors.primary.withAlpha(60)),
);

class _GreyChip extends StatelessWidget {
  final String label;
  const _GreyChip(this.label);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: CodingColors.letterBg,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
    ),
  );
}

class _AccuracyRing extends StatelessWidget {
  final double value;
  const _AccuracyRing({required this.value});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => SizedBox(
        width: 88,
        height: 88,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: v,
                strokeWidth: 8,
                strokeCap: StrokeCap.round,
                backgroundColor: AppColors.border,
                valueColor: const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${(v * 100).round()}%',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'Accuracy',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _StatBox({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: _cardDecoration,
      child: Column(
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '$value',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    ),
  );
}

class _TopicChip extends StatelessWidget {
  final String topic;
  const _TopicChip(this.topic);

  static const _icons = {
    'Loops': Icons.loop_rounded,
    'Functions': Icons.data_object_rounded,
    'Arrays': Icons.data_array_rounded,
    'Strings': Icons.text_fields_rounded,
    'Conditions': Icons.call_split_rounded,
    'Operators': Icons.calculate_outlined,
    'Variables': Icons.label_outline_rounded,
    'Data Types': Icons.category_outlined,
    'OOP': Icons.account_tree_outlined,
  };

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.primary.withAlpha(70)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          _icons[topic] ?? Icons.code_rounded,
          size: 16,
          color: AppColors.primaryDark,
        ),
        const SizedBox(width: 6),
        Text(
          topic,
          style: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    ),
  );
}

/// Animates an integer from 0 to [value].
class _CountUp extends StatelessWidget {
  final int value;
  final Widget Function(int) builder;
  const _CountUp({required this.value, required this.builder});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value.toDouble()),
    duration: const Duration(milliseconds: 700),
    curve: Curves.easeOutCubic,
    builder: (_, v, _) => builder(v.round()),
  );
}

/// Bottom sheet listing every question with the student's answer and the explanation.
void showCodingReview(BuildContext context, List<CodingAnswer> answers) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      builder: (_, controller) => ListView.separated(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        itemCount: answers.length + 1,
        separatorBuilder: (_, i) => Padding(
          padding: EdgeInsets.symmetric(vertical: i == 0 ? 8 : 20),
          child: i == 0
              ? const SizedBox.shrink()
              : const Divider(color: AppColors.border),
        ),
        itemBuilder: (_, i) {
          if (i == 0) {
            return Column(
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Review Answers',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            );
          }
          return _ReviewItem(number: i, answer: answers[i - 1]);
        },
      ),
    ),
  );
}

class _ReviewItem extends StatelessWidget {
  final int number;
  final CodingAnswer answer;
  const _ReviewItem({required this.number, required this.answer});

  @override
  Widget build(BuildContext context) {
    final q = answer.question;
    final meta = GoogleFonts.inter(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: AppColors.textMuted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Q$number',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 8),
            Text('${q.topic} · ${q.difficulty}', style: meta),
            const Spacer(),
            if (!answer.answered) Text('Not answered', style: meta),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          q.prompt,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        if (q.isArrange) ...[
          for (var i = 0; i < q.blocks.length; i++)
            ArrangeBlockTile(
              number: i + 1,
              code: (answer.order ?? q.blocks)[i],
              correct: answer.order != null && answer.order![i] == q.blocks[i],
            ),
          ArrangeResultCard(
            correct: answer.correct,
            explanation: q.explanation,
            correctOrder: q.blocks,
          ),
        ] else ...[
          CodeSnippetCard(
            question: q,
            filledBlank: q.mode == CodingMode.completeCode
                ? q.options[q.correct]
                : null,
          ),
          const SizedBox(height: 12),
          for (var o = 0; o < q.options.length; o++)
            CodingOptionTile(
              letter: String.fromCharCode(65 + o),
              text: q.options[o],
              look: o == q.correct
                  ? OptionLook.correct
                  : (o == answer.selected
                        ? OptionLook.wrong
                        : OptionLook.normal),
            ),
          CodingFeedbackCard(
            correct: answer.correct,
            explanation: q.explanation,
          ),
        ],
      ],
    );
  }
}
