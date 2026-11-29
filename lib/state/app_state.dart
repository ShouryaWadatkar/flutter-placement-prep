import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_data.dart';

/// App-wide state, saved on the device with SharedPreferences.
///
/// There is no backend: accounts are local to this device, and each email
/// address gets its own profile and quiz history. Passwords are checked for
/// format only and never stored.
class AppState extends ChangeNotifier {
  AppState._(this._prefs);

  final SharedPreferences _prefs;

  static const _kOnboarding = 'onboardingSeen';
  static const _kCurrentUser = 'currentUser';
  static String _kProfile(String email) => 'user:$email:profile';
  static String _kAttempts(String email) => 'user:$email:attempts';

  bool onboardingSeen = false;
  UserProfile? profile;
  List<QuizAttempt> attempts = [];

  bool get isLoggedIn => profile != null;

  static Future<AppState> load() async {
    final state = AppState._(await SharedPreferences.getInstance());
    state._restore();
    return state;
  }

  void _restore() {
    onboardingSeen = _prefs.getBool(_kOnboarding) ?? false;
    final email = _prefs.getString(_kCurrentUser);
    if (email != null) _loadUser(email);
  }

  void _loadUser(String email) {
    final p = _prefs.getString(_kProfile(email));
    profile = p == null
        ? UserProfile(name: _nameFromEmail(email), email: email)
        : UserProfile.fromJson(jsonDecode(p));
    final a = _prefs.getString(_kAttempts(email));
    attempts = a == null
        ? []
        : (jsonDecode(a) as List)
              .map((e) => QuizAttempt.fromJson(e as Map<String, dynamic>))
              .toList();
  }

  static String _nameFromEmail(String email) {
    final local = email
        .split('@')
        .first
        .replaceAll(RegExp(r'[._\-0-9]+'), ' ')
        .trim();
    if (local.isEmpty) return 'Student';
    return local
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  // ─── Account ─────────────────────────────────────────────────────────────

  Future<void> completeOnboarding() async {
    onboardingSeen = true;
    await _prefs.setBool(_kOnboarding, true);
  }

  Future<void> signUp({required String name, required String email}) async {
    email = email.trim().toLowerCase();
    await _prefs.setString(_kCurrentUser, email);
    _loadUser(email);
    profile = profile!.copyWith(name: name.trim());
    await _saveProfile();
    await completeOnboarding();
    notifyListeners();
  }

  Future<void> logIn(String email) async {
    email = email.trim().toLowerCase();
    await _prefs.setString(_kCurrentUser, email);
    _loadUser(email);
    await _saveProfile();
    await completeOnboarding();
    notifyListeners();
  }

  Future<void> logOut() async {
    await _prefs.remove(_kCurrentUser);
    profile = null;
    attempts = [];
    notifyListeners();
  }

  Future<void> updateProfile(UserProfile updated) async {
    profile = updated.copyWith(
      email: profile!.email,
    ); // email is the account key
    await _saveProfile();
    notifyListeners();
  }

  Future<void> _saveProfile() async {
    final p = profile;
    if (p != null) {
      await _prefs.setString(_kProfile(p.email), jsonEncode(p.toJson()));
    }
  }

  // ─── Remembered quiz settings ────────────────────────────────────────────

  /// Last options picked on a setup screen ("coding" or "test"), so the next
  /// quiz can start with one tap.
  Map<String, String> lastSettings(String key) {
    final raw = _prefs.getString('settings:$key');
    return raw == null ? {} : Map<String, String>.from(jsonDecode(raw) as Map);
  }

  Future<void> saveSettings(String key, Map<String, String> values) =>
      _prefs.setString('settings:$key', jsonEncode(values));

  // ─── Quiz history ────────────────────────────────────────────────────────

  Future<void> addAttempt(QuizAttempt attempt) async {
    attempts = [attempt, ...attempts];
    final p = profile;
    if (p != null) {
      await _prefs.setString(
        _kAttempts(p.email),
        jsonEncode(attempts.map((a) => a.toJson()).toList()),
      );
    }
    notifyListeners();
  }

  List<QuizAttempt> attemptsOf(AttemptKind kind) =>
      attempts.where((a) => a.kind == kind).toList();

  static int averagePercent(List<QuizAttempt> list) => list.isEmpty
      ? 0
      : (list.map((a) => a.percent).reduce((a, b) => a + b) / list.length)
            .round();

  static int bestPercent(List<QuizAttempt> list) => list.isEmpty
      ? 0
      : list.map((a) => a.percent).reduce((a, b) => a > b ? a : b);

  /// Average score of the last 10 quizzes of any kind.
  int get readinessPercent => averagePercent(attempts.take(10).toList());

  /// Days in a row, ending today or yesterday, with at least one quiz.
  int streakDays({DateTime? now}) {
    final today = _day(now ?? DateTime.now());
    final days = attempts.map((a) => _day(a.date)).toSet();
    var cursor = days.contains(today)
        ? today
        : today.subtract(const Duration(days: 1));
    var streak = 0;
    while (days.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Questions answered today across all quizzes.
  int questionsToday({DateTime? now}) {
    final today = _day(now ?? DateTime.now());
    return attempts
        .where((a) => _day(a.date) == today)
        .fold(0, (sum, a) => sum + a.answered);
  }

  /// Accuracy per topic across all attempts, weakest first.
  List<TopicStat> topicStats() => topicStatsOf(attempts);

  static List<TopicStat> topicStatsOf(List<QuizAttempt> list) {
    final totals = <String, List<int>>{};
    for (final a in list) {
      a.topics.forEach((topic, r) {
        final t = totals.putIfAbsent(topic, () => [0, 0]);
        t[0] += r[0];
        t[1] += r[1];
      });
    }
    final stats =
        totals.entries
            .map((e) => TopicStat.fromKey(e.key, e.value[0], e.value[1]))
            .toList()
          ..sort((a, b) => a.accuracy.compareTo(b.accuracy));
    return stats;
  }

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
}

/// "Today", "Yesterday", "3 days ago" or a date.
String relativeDay(DateTime date, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final diff = DateTime(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime(date.year, date.month, date.day)).inDays;
  if (diff <= 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return '$diff days ago';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${date.day} ${months[date.month - 1]}';
}
