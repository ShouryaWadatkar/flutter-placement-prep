import 'questions.dart';

/// A practice test in progress, saved on the device after every answer so the
/// student can continue if the app closes or the connection drops.
class TestSession {
  final String? category;
  final String difficulty;
  final int timeMinutes;
  final List<AptitudeQuestion> questions;
  final Map<int, int> answers;
  final Set<int> flagged;
  final int current;
  final int secondsLeft;
  final DateTime savedAt;

  const TestSession({
    required this.category,
    required this.difficulty,
    required this.timeMinutes,
    required this.questions,
    required this.answers,
    required this.flagged,
    required this.current,
    required this.secondsLeft,
    required this.savedAt,
  });

  String get title => category ?? 'Mixed Aptitude Test';

  /// Sessions older than a day are dropped rather than offered.
  bool get isStale => DateTime.now().difference(savedAt).inHours >= 24;

  String get timeLeftText =>
      '${(secondsLeft ~/ 60).toString().padLeft(2, '0')}:${(secondsLeft % 60).toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
    'category': category,
    'difficulty': difficulty,
    'timeMinutes': timeMinutes,
    'questions': questions.map((q) => q.toJson()).toList(),
    'answers': answers.map((k, v) => MapEntry('$k', v)),
    'flagged': flagged.toList(),
    'current': current,
    'secondsLeft': secondsLeft,
    'savedAt': savedAt.toIso8601String(),
  };

  factory TestSession.fromJson(Map<String, dynamic> j) => TestSession(
    category: j['category'] as String?,
    difficulty: j['difficulty'] as String? ?? 'Easy',
    timeMinutes: j['timeMinutes'] as int? ?? 20,
    questions: [
      for (final q in j['questions'] as List)
        AptitudeQuestion.fromJson(Map<String, dynamic>.from(q as Map)),
    ],
    answers: (j['answers'] as Map? ?? const {}).map(
      (k, v) => MapEntry(int.parse(k as String), v as int),
    ),
    flagged: {...List<int>.from(j['flagged'] as List? ?? const [])},
    current: j['current'] as int? ?? 0,
    secondsLeft: j['secondsLeft'] as int? ?? 0,
    savedAt: DateTime.parse(j['savedAt'] as String),
  );
}
