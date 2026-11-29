import 'campus.dart';

class UserProfile {
  final String name;
  final String email;
  final String college;
  final String course;
  final String year;
  final String branch;
  final UserRole role;

  /// Staff role asked for at sign-up and waiting for an admin to approve.
  final UserRole? requestedRole;

  const UserProfile({
    required this.name,
    required this.email,
    this.college = '',
    this.course = '',
    this.year = '',
    this.branch = '',
    this.role = UserRole.student,
    this.requestedRole,
  });

  /// Signed up as staff, not approved yet.
  bool get awaitingApproval =>
      requestedRole != null && role == UserRole.student;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : ''))
        .toUpperCase();
  }

  UserProfile copyWith({
    String? name,
    String? email,
    String? college,
    String? course,
    String? year,
    String? branch,
    UserRole? role,
    UserRole? Function()? requestedRole,
  }) => UserProfile(
    name: name ?? this.name,
    email: email ?? this.email,
    college: college ?? this.college,
    course: course ?? this.course,
    year: year ?? this.year,
    branch: branch ?? this.branch,
    role: role ?? this.role,
    requestedRole: requestedRole == null ? this.requestedRole : requestedRole(),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'email': email,
    'college': college,
    'course': course,
    'year': year,
    'branch': branch,
    'role': role.name,
    if (requestedRole != null) 'requestedRole': requestedRole!.name,
  };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    name: j['name'] as String? ?? '',
    email: j['email'] as String? ?? '',
    college: j['college'] as String? ?? '',
    course: j['course'] as String? ?? '',
    year: j['year'] as String? ?? '',
    branch: j['branch'] as String? ?? '',
    role: UserRole.fromName(j['role'] as String?),
    requestedRole: j['requestedRole'] == null
        ? null
        : UserRole.fromName(j['requestedRole'] as String),
  );
}

enum AttemptKind { test, coding, interview }

/// One finished quiz.
class QuizAttempt {
  final AttemptKind kind;

  /// Test category (e.g. "Logical Reasoning") or coding mode label.
  final String title;

  /// Extra info shown in history, e.g. "Python · Easy".
  final String detail;
  final int correct;
  final int total;
  final int answered;
  final int seconds;
  final DateTime date;

  /// Per-topic results: topic -> [correct, total].
  final Map<String, List<int>> topics;

  const QuizAttempt({
    required this.kind,
    required this.title,
    this.detail = '',
    required this.correct,
    required this.total,
    required this.answered,
    required this.seconds,
    required this.date,
    this.topics = const {},
  });

  int get percent => total == 0 ? 0 : (correct / total * 100).round();

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'title': title,
    'detail': detail,
    'correct': correct,
    'total': total,
    'answered': answered,
    'seconds': seconds,
    'date': date.toIso8601String(),
    'topics': topics,
  };

  factory QuizAttempt.fromJson(Map<String, dynamic> j) => QuizAttempt(
    kind: AttemptKind.values.byName(j['kind'] as String),
    title: j['title'] as String,
    detail: j['detail'] as String? ?? '',
    correct: j['correct'] as int,
    total: j['total'] as int,
    answered: j['answered'] as int? ?? j['total'] as int,
    seconds: j['seconds'] as int? ?? 0,
    date: DateTime.parse(j['date'] as String),
    topics: ((j['topics'] as Map?) ?? {}).map(
      (k, v) => MapEntry(k as String, List<int>.from(v as List)),
    ),
  );
}

/// Accuracy for one topic across all attempts.
class TopicStat {
  /// Test category, or "Coding" for coding practice modes.
  final String category;
  final String topic;
  final int correct;
  final int total;
  const TopicStat(this.category, this.topic, this.correct, this.total);

  /// Attempt topic keys look like "Category: Topic".
  factory TopicStat.fromKey(String key, int correct, int total) {
    final i = key.indexOf(': ');
    return i < 0
        ? TopicStat('', key, correct, total)
        : TopicStat(key.substring(0, i), key.substring(i + 2), correct, total);
  }

  bool get isCoding => category == 'Coding';
  double get accuracy => total == 0 ? 0 : correct / total;
}
