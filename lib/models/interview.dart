/// Mock-interview questions and the scoring of spoken or typed answers.
library;

class InterviewQuestion {
  final String id;

  /// "Software Engineer", "Frontend Dev", "Data Analyst" or "Any".
  final String role;

  /// "technical" or "hr".
  final String format;
  final String question;

  /// Each key point is a list of phrases; it counts as covered when the
  /// answer contains any one of them.
  final List<List<String>> keyPoints;
  final String modelAnswer;

  const InterviewQuestion({
    required this.id,
    required this.role,
    required this.format,
    required this.question,
    required this.keyPoints,
    required this.modelAnswer,
  });

  factory InterviewQuestion.fromJson(Map<String, dynamic> j) =>
      InterviewQuestion(
        id: j['id'] as String,
        role: j['role'] as String,
        format: j['format'] as String,
        question: j['question'] as String,
        keyPoints: [
          for (final p in j['keyPoints'] as List) List<String>.from(p as List),
        ],
        modelAnswer: j['modelAnswer'] as String,
      );
}

/// Feedback for one answer.
class AnswerFeedback {
  final InterviewQuestion question;
  final String transcript;
  final Duration duration;
  final bool spoken;

  final int words;
  final int fillers;

  /// Indexes into [InterviewQuestion.keyPoints] that the answer covered.
  final List<int> covered;

  /// 0–100.
  final int score;

  const AnswerFeedback({
    required this.question,
    required this.transcript,
    required this.duration,
    required this.spoken,
    required this.words,
    required this.fillers,
    required this.covered,
    required this.score,
  });

  bool get skipped => words == 0;
  double get coverage => question.keyPoints.isEmpty
      ? 0
      : covered.length / question.keyPoints.length;
  double get fillerRatio => words == 0 ? 0 : fillers / words;

  /// Words per minute; null for typed answers.
  int? get wpm => !spoken || duration.inSeconds < 5
      ? null
      : (words / (duration.inSeconds / 60)).round();

  /// 0–1: fewer filler words and complete sentences read as clearer.
  double get clarity => skipped ? 0 : (1 - (fillerRatio * 6)).clamp(0.3, 1.0);

  String get clarityLabel => clarity >= 0.85
      ? 'Very Clear'
      : clarity >= 0.65
      ? 'Clear'
      : 'Many fillers';

  String get paceLabel {
    final w = wpm;
    if (w == null) return spoken ? 'Too short' : 'Typed';
    if (w < 100) return 'Slow';
    if (w > 170) return 'Fast';
    return 'Optimal';
  }

  /// Long enough answers with few fillers come across as confident.
  String get confidence {
    if (words >= 40 && fillerRatio < 0.05) return 'High';
    if (words >= 20) return 'Medium';
    return 'Low';
  }

  String get overallLabel => score >= 75
      ? 'Strong'
      : score >= 50
      ? 'Good'
      : score > 0
      ? 'Needs work'
      : 'Skipped';

  /// Readable name for a key point: its first phrase.
  String pointName(int i) => question.keyPoints[i].first;
}

/// Scores answers. Pure Dart so it can be unit-tested.
class InterviewScorer {
  static const fillerWords = [
    'um',
    'uh',
    'umm',
    'uhh',
    'like',
    'basically',
    'actually',
    'you know',
    'kind of',
    'sort of',
  ];

  static AnswerFeedback score(
    InterviewQuestion q,
    String transcript, {
    required Duration duration,
    required bool spoken,
  }) {
    final text = transcript.toLowerCase();
    final words = RegExp(r"[a-z0-9']+").allMatches(text).length;
    var fillers = 0;
    for (final f in fillerWords) {
      fillers += RegExp('\\b${RegExp.escape(f)}\\b').allMatches(text).length;
    }
    final covered = [
      for (var i = 0; i < q.keyPoints.length; i++)
        if (q.keyPoints[i].any((phrase) => text.contains(phrase.toLowerCase())))
          i,
    ];
    if (words == 0) {
      return AnswerFeedback(
        question: q,
        transcript: '',
        duration: duration,
        spoken: spoken,
        words: 0,
        fillers: 0,
        covered: const [],
        score: 0,
      );
    }
    final coverage = q.keyPoints.isEmpty
        ? 0.0
        : covered.length / q.keyPoints.length;
    final length = (words / 60).clamp(0.0, 1.0);
    final fluency = (1 - (fillers / words) * 5).clamp(0.0, 1.0);
    final score = (coverage * 70 + length * 15 + fluency * 15).round().clamp(
      0,
      100,
    );
    return AnswerFeedback(
      question: q,
      transcript: transcript.trim(),
      duration: duration,
      spoken: spoken,
      words: words,
      fillers: fillers,
      covered: covered,
      score: score,
    );
  }
}

/// Totals for a finished interview, shown on the result screen.
class InterviewSummary {
  final List<AnswerFeedback> answers;
  const InterviewSummary(this.answers);

  List<AnswerFeedback> get _answered =>
      answers.where((a) => !a.skipped).toList();

  double _avg(double Function(AnswerFeedback) f) {
    final a = _answered;
    return a.isEmpty ? 0 : a.map(f).reduce((x, y) => x + y) / a.length;
  }

  /// Average answer score, counting skipped questions as 0.
  int get overall => answers.isEmpty
      ? 0
      : (answers.map((a) => a.score).reduce((x, y) => x + y) / answers.length)
            .round();

  double get technicalDepth => _avg((a) => a.coverage);
  double get clarity => _avg((a) => a.clarity);
  double get communication => _avg((a) => (a.words / 60).clamp(0.0, 1.0));
  double get confidence => _avg(
    (a) => switch (a.confidence) {
      'High' => 0.9,
      'Medium' => 0.65,
      _ => 0.35,
    },
  );
}
