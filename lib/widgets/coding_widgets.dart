import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/theme.dart';
import '../models/questions.dart';

/// Fira Code, falling back to the platform monospace font until it has loaded.
TextStyle _mono({
  double? fontSize,
  double? height,
  FontWeight? fontWeight,
  double? letterSpacing,
  Color? color,
}) => GoogleFonts.firaCode(
  fontSize: fontSize,
  height: height,
  fontWeight: fontWeight,
  letterSpacing: letterSpacing,
  color: color,
).copyWith(fontFamilyFallback: const ['monospace', 'Courier New', 'Courier']);

/// Colours from the Coding Practice Figma screens.
class CodingColors {
  static const codeBg = Color(0xFFFAF9F6);
  static const codeBorder = Color(0xFFEFE8E1);
  static const divider = Color(0xFFECE4DC);
  static const dot = Color(0xFFC0A69A);
  static const blankBg = Color(0xFFEFECE5);
  static const blankLine = Color(0xFFC06D50);
  static const correctBg = Color(0xFFFDECE7);
  static const correctBorder = Color(0xFFF5C5B5);
  static const letterBg = Color(0xFFF2F0EB);
  static const radio = Color(0xFFB5AEA4);
  static const timerBg = Color(0xFFF6ECE8);
  static const tipBg = Color(0xFFF7F4F0);
  static const tipBorder = Color(0xFFECE7DE);
  static const tipIcon = Color(0xFF9E4828);
}

/// Top bar: back button, centred title, timer pill.
class CodingTopBar extends StatelessWidget {
  final String title;
  final String? time;
  final VoidCallback onBack;
  const CodingTopBar({
    super.key,
    required this.title,
    required this.onBack,
    this.time,
  });

  @override
  Widget build(BuildContext context) {
    final timer = time == null
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: CodingColors.timerBg,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.access_time_rounded,
                  size: 14,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 4),
                Text(
                  time!,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: SizedBox(
        height: 40,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Title is centred on the screen, clear of the button and timer.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 88),
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Row(
              children: [
                _PressScale(
                  onTap: onBack,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      size: 20,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const Spacer(),
                ?timer,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "Question n of N" with a progress bar that animates between questions.
class CodingProgressHeader extends StatelessWidget {
  final int current; // zero-based
  final int total;
  const CodingProgressHeader({
    super.key,
    required this.current,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final value = (current + 1) / total;
    return Padding(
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
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                '${(value * 100).round()}% completed',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: value),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: AppColors.border,
                valueColor: const AlwaysStoppedAnimation(AppColors.primary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Read-only code card. Lines scroll sideways instead of wrapping.
/// In Complete the Code, `___` is drawn as a blank that fills in once answered.
class CodeSnippetCard extends StatelessWidget {
  final CodingQuestion question;
  final String? filledBlank;
  const CodeSnippetCard({super.key, required this.question, this.filledBlank});

  bool get _numbered => question.mode != CodingMode.outputPrediction;

  @override
  Widget build(BuildContext context) {
    final lines = question.code.split('\n');
    final codeStyle = _mono(
      fontSize: 14,
      height: 1.6,
      fontWeight: FontWeight.w600,
      color: AppColors.textPrimary,
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CodingColors.codeBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CodingColors.codeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: CodingColors.dot,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              const SizedBox(width: 4),
              Text(
                question.language.toUpperCase(),
                style: _mono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                'read-only',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: CodingColors.divider, height: 1),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < lines.length; i++)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (_numbered) ...[
                        SizedBox(
                          width: 18,
                          child: Text(
                            '${i + 1}',
                            textAlign: TextAlign.right,
                            style: _mono(
                              fontSize: 13,
                              height: 1.6,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                      ],
                      ..._lineSpans(lines[i], codeStyle),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _lineSpans(String line, TextStyle style) {
    if (!line.contains('___')) return [Text(line, style: style)];
    final parts = line.split('___');
    return [
      Text(parts.first, style: style),
      AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1),
        decoration: BoxDecoration(
          color: filledBlank != null
              ? CodingColors.correctBg
              : CodingColors.blankBg,
          borderRadius: BorderRadius.circular(4),
          border: Border(
            bottom: BorderSide(
              color: filledBlank != null
                  ? AppColors.primary
                  : CodingColors.blankLine,
              width: 2,
            ),
          ),
        ),
        child: Text(
          filledBlank ?? '______',
          style: style.copyWith(
            fontWeight: FontWeight.bold,
            color: filledBlank != null
                ? AppColors.primary
                : AppColors.textMuted,
          ),
        ),
      ),
      Text(parts.sublist(1).join('___'), style: style),
    ];
  }
}

enum OptionLook { normal, selected, correct, wrong }

/// Answer option: letter tile, text and a radio / result mark on the right.
class CodingOptionTile extends StatelessWidget {
  final String letter;
  final String text;
  final OptionLook look;
  final VoidCallback? onTap;
  const CodingOptionTile({
    super.key,
    required this.letter,
    required this.text,
    required this.look,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final (bg, border, width) = switch (look) {
      OptionLook.selected => (AppColors.primaryLight, AppColors.primary, 1.5),
      OptionLook.correct => (CodingColors.correctBg, AppColors.primary, 1.5),
      OptionLook.wrong => (AppColors.errorLight, AppColors.error, 1.5),
      OptionLook.normal => (AppColors.surface, AppColors.border, 1.0),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _PressScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border, width: width),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: CodingColors.letterBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  letter,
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
                  text,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _mark(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mark() {
    switch (look) {
      case OptionLook.correct:
      case OptionLook.wrong:
        final ok = look == OptionLook.correct;
        return Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: ok ? AppColors.primary : AppColors.error,
            shape: BoxShape.circle,
          ),
          child: Icon(
            ok ? Icons.check : Icons.close,
            size: 14,
            color: Colors.white,
          ),
        );
      case OptionLook.selected:
      case OptionLook.normal:
        final sel = look == OptionLook.selected;
        return Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: sel ? AppColors.primary : CodingColors.radio,
              width: 1.5,
            ),
          ),
          child: sel
              ? Center(
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                )
              : null,
        );
    }
  }
}

/// "Correct! +1 PT ADDED" / "Not quite" card with the explanation.
class CodingFeedbackCard extends StatelessWidget {
  final bool correct;
  final String explanation;
  final String? correctAnswer;
  const CodingFeedbackCard({
    super.key,
    required this.correct,
    required this.explanation,
    this.correctAnswer,
  });

  @override
  Widget build(BuildContext context) {
    final accent = correct ? AppColors.primary : AppColors.error;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: correct ? CodingColors.correctBg : AppColors.errorLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: correct
              ? CodingColors.correctBorder
              : AppColors.error.withAlpha(70),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  correct ? Icons.check : Icons.close,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  correct ? 'Correct!' : 'Not quite',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (correct)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '+1 PT ADDED',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          if (!correct && correctAnswer != null) ...[
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
                children: [
                  const TextSpan(text: 'Correct answer: '),
                  TextSpan(
                    text: correctAnswer,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
          ],
          if (explanation.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              explanation,
              style: GoogleFonts.inter(
                fontSize: 13,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One code block in Arrange the Code.
class ArrangeBlockTile extends StatelessWidget {
  final int number;
  final String code;

  /// null while arranging; true/false once checked.
  final bool? correct;
  final Widget? handle;
  const ArrangeBlockTile({
    super.key,
    required this.number,
    required this.code,
    this.correct,
    this.handle,
  });

  @override
  Widget build(BuildContext context) {
    final checked = correct != null;
    final accent = correct == false ? AppColors.error : AppColors.primary;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: checked ? accent : AppColors.border,
          width: checked ? 1.5 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: checked ? accent : CodingColors.letterBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$number',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: checked ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text(
                code,
                style: _mono(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (checked)
            Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: CodingColors.letterBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                correct! ? Icons.check : Icons.close,
                size: 16,
                color: accent,
              ),
            )
          else
            ?handle,
        ],
      ),
    );
  }
}

/// Grey tip card shown above the button in Arrange the Code.
class CodingTipCard extends StatelessWidget {
  final String text;
  const CodingTipCard({super.key, required this.text});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: CodingColors.tipBg,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: CodingColors.tipBorder),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          color: CodingColors.tipIcon,
          size: 18,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.inter(
              fontSize: 12,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    ),
  );
}

/// White card with a coral left edge: "Correct Order!" / "Not quite".
class ArrangeResultCard extends StatelessWidget {
  final bool correct;
  final String explanation;

  /// Shown when the student's order was wrong.
  final List<String>? correctOrder;
  const ArrangeResultCard({
    super.key,
    required this.correct,
    required this.explanation,
    this.correctOrder,
  });

  @override
  Widget build(BuildContext context) {
    final accent = correct ? AppColors.primary : AppColors.error;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      correct
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      color: accent,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            correct ? 'Correct Order!' : 'Not quite',
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            explanation,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              height: 1.4,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          if (!correct && correctOrder != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              'Correct order',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: CodingColors.codeBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: CodingColors.codeBorder,
                                ),
                              ),
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Text(
                                  [
                                    for (
                                      var i = 0;
                                      i < correctOrder!.length;
                                      i++
                                    )
                                      '${i + 1}  ${correctOrder![i]}',
                                  ].join('\n'),
                                  style: _mono(
                                    fontSize: 13,
                                    height: 1.6,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom action bar with the main button.
class CodingBottomButton extends StatelessWidget {
  final String label;
  final bool showArrow;
  final VoidCallback? onTap;
  final Widget? above;
  const CodingBottomButton({
    super.key,
    required this.label,
    this.onTap,
    this.showArrow = false,
    this.above,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (above != null) ...[above!, const SizedBox(height: 12)],
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: onTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  disabledBackgroundColor: AppColors.border,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: enabled ? Colors.white : AppColors.textMuted,
                      ),
                    ),
                    if (showArrow) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: enabled ? Colors.white : AppColors.textMuted,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shrinks slightly while pressed, for tactile feedback.
class _PressScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _PressScale({required this.child, this.onTap});

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.98 : 1,
        duration: const Duration(milliseconds: 90),
        child: widget.child,
      ),
    );
  }
}
