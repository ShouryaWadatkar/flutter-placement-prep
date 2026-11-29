import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/campus.dart';
import '../models/resume.dart';
import '../models/user_data.dart';

/// App-wide state, saved on the device with SharedPreferences.
///
/// There is no backend: accounts are local to this device, and each email
/// address gets its own profile and quiz history. Passwords are checked for
/// format only and never stored.
class AppState extends ChangeNotifier {
  AppState._(this._prefs);

  final SharedPreferences _prefs;

  /// Shared with [CampusStore] so both read the same saved data.
  SharedPreferences get prefs => _prefs;

  static const _kOnboarding = 'onboardingSeen';
  static const _kCurrentUser = 'currentUser';
  static String _kProfile(String email) => 'user:$email:profile';
  static String _kAttempts(String email) => 'user:$email:attempts';
  static const _kAccounts = 'accounts';

  /// Written by admins in [CampusStore]: email -> role name, and blocked emails.
  static const kRoleOverrides = 'campus:roles';
  static const kDeactivated = 'campus:deactivated';

  bool onboardingSeen = false;
  UserProfile? profile;
  List<QuizAttempt> attempts = [];

  bool get isLoggedIn => profile != null;
  UserRole get role => profile?.role ?? UserRole.student;

  static Future<AppState> load() async {
    final state = AppState._(await SharedPreferences.getInstance());
    state._restore();
    return state;
  }

  void _restore() {
    onboardingSeen = _prefs.getBool(_kOnboarding) ?? false;
    final email = _prefs.getString(_kCurrentUser);
    if (email == null) return;
    if (isDeactivated(email)) {
      _prefs.remove(_kCurrentUser);
      return;
    }
    _loadUser(email);
  }

  void _loadUser(String email) {
    final p = _prefs.getString(_kProfile(email));
    profile = p == null
        ? UserProfile(name: _nameFromEmail(email), email: email)
        : UserProfile.fromJson(jsonDecode(p));
    final override = _roleOverrides()[email];
    if (override != null) {
      profile = profile!.copyWith(role: UserRole.fromName(override));
    }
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

  Future<void> signUp({
    required String name,
    required String email,
    UserRole role = UserRole.student,
  }) async {
    email = email.trim().toLowerCase();
    await _prefs.setString(_kCurrentUser, email);
    await _registerAccount(email);
    // A fresh sign-up sets the role; drop any older admin override for this email.
    final overrides = _roleOverrides()..remove(email);
    await _prefs.setString(kRoleOverrides, jsonEncode(overrides));
    _loadUser(email);
    profile = profile!.copyWith(name: name.trim(), role: role);
    await _saveProfile();
    await completeOnboarding();
    notifyListeners();
  }

  /// Returns an error message instead of logging in when the account is blocked.
  Future<String?> logIn(String email) async {
    email = email.trim().toLowerCase();
    if (isDeactivated(email)) {
      return 'This account has been deactivated. Contact your placement office.';
    }
    await _prefs.setString(_kCurrentUser, email);
    await _registerAccount(email);
    _loadUser(email);
    await _saveProfile();
    await completeOnboarding();
    notifyListeners();
    return null;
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

  // ─── Accounts on this device (read by staff screens) ─────────────────────

  bool isDeactivated(String email) =>
      (_prefs.getStringList(kDeactivated) ?? const []).contains(
        email.trim().toLowerCase(),
      );

  Map<String, String> _roleOverrides() {
    final raw = _prefs.getString(kRoleOverrides);
    return raw == null ? {} : Map<String, String>.from(jsonDecode(raw) as Map);
  }

  Future<void> _registerAccount(String email) async {
    final list = _prefs.getStringList(_kAccounts) ?? [];
    if (!list.contains(email)) {
      await _prefs.setStringList(_kAccounts, [...list, email]);
    }
  }

  /// Every account that has signed in on this device, with its quiz history.
  List<(UserProfile, List<QuizAttempt>)> localAccounts() {
    return [
      for (final email in _prefs.getStringList(_kAccounts) ?? const <String>[])
        (_readProfile(email), _readAttempts(email)),
    ];
  }

  UserProfile _readProfile(String email) {
    final p = _prefs.getString(_kProfile(email));
    final profile = p == null
        ? UserProfile(name: _nameFromEmail(email), email: email)
        : UserProfile.fromJson(jsonDecode(p));
    final override = _roleOverrides()[email];
    return override == null
        ? profile
        : profile.copyWith(role: UserRole.fromName(override));
  }

  List<QuizAttempt> _readAttempts(String email) {
    final a = _prefs.getString(_kAttempts(email));
    return a == null
        ? []
        : (jsonDecode(a) as List)
              .map((e) => QuizAttempt.fromJson(e as Map<String, dynamic>))
              .toList();
  }

  // ─── Resume ──────────────────────────────────────────────────────────────

  /// The signed-in user's resume; a new one starts with their name and email.
  ResumeData get resume {
    final p = profile;
    if (p == null) return const ResumeData();
    final raw = _prefs.getString('user:${p.email}:resume');
    if (raw == null) return ResumeData(name: p.name, email: p.email);
    return ResumeData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveResume(ResumeData r) async {
    final p = profile;
    if (p == null) return;
    await _prefs.setString(
      'user:${p.email}:resume',
      jsonEncode(r.copyWith(updated: DateTime.now()).toJson()),
    );
    notifyListeners();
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
