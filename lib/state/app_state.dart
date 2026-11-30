import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/cloud.dart';
import '../data/demo_campus.dart';
import '../models/campus.dart';
import '../models/resume.dart';
import '../models/test_session.dart';
import '../models/user_data.dart';

/// App-wide state, saved on the device with SharedPreferences.
///
/// When Firebase is connected ([Cloud.instance]), accounts are real Firebase
/// accounts and every change is also saved to Firestore, so it follows the
/// user to other devices and staff can see it. Without Firebase (tests, or no
/// connection at start-up) accounts are local to this device and passwords
/// are checked for format only.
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
    // Device-only mode: the demo campus accounts log in with their demo
    // name, role and branch (e.g. priya.menon@demo.college.edu is faculty).
    final demo = DemoCampus.accountFor(email);
    profile = p != null
        ? UserProfile.fromJson(jsonDecode(p))
        : demo ?? UserProfile(name: _nameFromEmail(email), email: email);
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

  /// Creates an account. Returns an error message, or null on success.
  ///
  /// With Firebase the user is not logged in afterwards ([isLoggedIn] stays
  /// false): they must click the verification link first. Staff roles become
  /// a request for an admin to approve. Without Firebase (device-only mode)
  /// the account is logged in at once with the chosen role.
  Future<String?> signUp({
    required String name,
    required String email,
    UserRole role = UserRole.student,
    String? password,
  }) async {
    email = email.trim().toLowerCase();
    final cloud = Cloud.instance;
    if (cloud != null && password != null) {
      final error = await cloud.signUp(
        name: name.trim(),
        email: email,
        password: password,
        role: role,
      );
      if (error != null) return error;
      await completeOnboarding();
      return null;
    }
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
    return null;
  }

  /// Returns an error message instead of logging in when the account is
  /// blocked or (with Firebase) the password is wrong or the email is not
  /// verified yet.
  Future<String?> logIn(String email, {String? password}) async {
    email = email.trim().toLowerCase();
    final cloud = Cloud.instance;
    if (cloud != null && password != null) {
      final (data, error) = await cloud.logIn(email, password);
      if (error != null) return error;
      await _finishCloudLogIn(email, data!);
      return null;
    }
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

  /// Google sign-in (Firebase only). An empty error means the user cancelled.
  Future<String?> logInWithGoogle() async {
    final cloud = Cloud.instance;
    if (cloud == null) return 'Google sign-in needs an internet connection.';
    final (data, error) = await cloud.logInWithGoogle();
    if (error != null) return error;
    await _finishCloudLogIn(data!['email'] as String, data);
    return null;
  }

  Future<void> _finishCloudLogIn(
    String email,
    Map<String, dynamic> remote,
  ) async {
    email = email.trim().toLowerCase();
    await _prefs.setString(_kCurrentUser, email);
    await _registerAccount(email);
    _loadUser(email);
    // The cloud copy wins: the account may have been used on another device.
    final overrides = _roleOverrides()..remove(email);
    await _prefs.setString(kRoleOverrides, jsonEncode(overrides));
    _applyRemote(remote);
    await _pullFromCloud();
    await _saveProfile();
    await completeOnboarding();
    notifyListeners();
  }

  void _applyRemote(Map<String, dynamic> remote) {
    String? text(String k) {
      final v = remote[k];
      return v is String && v.isNotEmpty ? v : null;
    }

    final requested = text('requestedRole');
    profile = profile!.copyWith(
      name: text('name'),
      role: UserRole.fromName(remote['role'] as String?),
      requestedRole: () =>
          requested == null ? null : UserRole.fromName(requested),
      college: text('college'),
      course: text('course'),
      year: text('year'),
      branch: text('branch'),
    );
  }

  /// Re-reads the role from Firestore, e.g. after an admin approved a staff
  /// request. Returns an error message, or null.
  Future<String?> refreshProfile() async {
    final cloud = Cloud.instance;
    if (cloud == null || profile == null) return null;
    try {
      final remote = await cloud.fetchProfile().timeout(
        const Duration(seconds: 10),
      );
      if (remote == null) return 'Account not found.';
      _applyRemote(remote);
      await _saveProfile();
      notifyListeners();
      return null;
    } catch (_) {
      return 'No internet connection.';
    }
  }

  /// Deletes the account and everything saved for it, here and in the cloud.
  Future<String?> deleteAccount() async {
    final p = profile;
    if (p == null) return null;
    final cloud = Cloud.instance;
    if (cloud != null) {
      final error = await cloud.deleteAccount();
      if (error != null) return error;
    }
    for (final k in [
      _kProfile(p.email),
      _kAttempts(p.email),
      'user:${p.email}:resume',
    ]) {
      await _prefs.remove(k);
    }
    final list = (_prefs.getStringList(_kAccounts) ?? [])..remove(p.email);
    await _prefs.setStringList(_kAccounts, list);
    await _prefs.remove(_kCurrentUser);
    profile = null;
    attempts = [];
    notifyListeners();
    return null;
  }

  /// Copies the signed-in user's quizzes and resume from Firestore to the device.
  Future<void> _pullFromCloud() async {
    final cloud = Cloud.instance;
    final p = profile;
    if (cloud == null || p == null) return;
    try {
      final remote = await cloud.loadAttempts().timeout(
        const Duration(seconds: 10),
      );
      if (remote.isNotEmpty || attempts.isEmpty) {
        attempts = remote;
        await _prefs.setString(
          _kAttempts(p.email),
          jsonEncode(attempts.map((a) => a.toJson()).toList()),
        );
      }
      final r = await cloud.loadResume().timeout(const Duration(seconds: 10));
      if (r != null) {
        await _prefs.setString(
          'user:${p.email}:resume',
          jsonEncode(r.toJson()),
        );
      }
    } catch (_) {
      // Offline: keep what is on the device.
    }
  }

  /// Refreshes from Firestore when the app opens with a signed-in user.
  Future<void> syncOnStart() async {
    final cloud = Cloud.instance;
    final p = profile;
    if (cloud == null || p == null) return;
    if (cloud.auth.currentUser?.email?.toLowerCase() != p.email) return;
    await _pullFromCloud();
    notifyListeners();
  }

  /// Returns an error message, or null when the reset email was sent.
  Future<String?> sendPasswordReset(String email) async {
    final cloud = Cloud.instance;
    if (cloud == null) return 'Password reset needs an internet connection.';
    return cloud.sendPasswordReset(email.trim().toLowerCase());
  }

  /// Runs a cloud write without blocking the UI; failures stay local-only.
  static void _push(Future<void> Function(Cloud c) write) {
    final c = Cloud.instance;
    if (c == null || c.uid == null) return;
    write(c).catchError((_) {});
  }

  Future<void> logOut() async {
    final cloud = Cloud.instance;
    if (cloud != null) {
      try {
        await cloud.logOut();
      } catch (_) {}
    }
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
    final p = profile!;
    _push((c) => c.saveProfile(p));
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
    final saved = r.copyWith(updated: DateTime.now());
    await _prefs.setString(
      'user:${p.email}:resume',
      jsonEncode(saved.toJson()),
    );
    _push((c) => c.saveResume(saved));
    notifyListeners();
  }

  // ─── Unfinished test ──────────────────────────────────────────────────────

  String? get _kSession {
    final p = profile;
    return p == null ? null : 'user:${p.email}:testSession';
  }

  /// The test the student was taking when the app closed, if any.
  TestSession? get unfinishedTest {
    final key = _kSession;
    final raw = key == null ? null : _prefs.getString(key);
    if (raw == null) return null;
    try {
      final s = TestSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      return s.isStale || s.secondsLeft <= 0 ? null : s;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveTestSession(TestSession s) async {
    final key = _kSession;
    if (key != null) await _prefs.setString(key, jsonEncode(s.toJson()));
  }

  Future<void> clearTestSession() async {
    final key = _kSession;
    if (key != null && _prefs.containsKey(key)) {
      await _prefs.remove(key);
      notifyListeners();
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
    final summary = scoreSummary(attempts);
    _push((c) => c.addAttempt(attempt, summary));
    notifyListeners();
  }

  /// What staff screens show for a student: average scores and weak topics.
  static Map<String, dynamic> scoreSummary(List<QuizAttempt> list) {
    final tests = list.where((a) => a.kind == AttemptKind.test).toList();
    final coding = list.where((a) => a.kind == AttemptKind.coding).toList();
    return {
      'aptitude': tests.isEmpty ? null : averagePercent(tests),
      'coding': coding.isEmpty ? null : averagePercent(coding),
      'quizzes': list.length,
      'lastActive': list.isEmpty ? null : list.first.date.toIso8601String(),
      'weakTopics': topicStatsOf(
        list,
      ).where((t) => t.accuracy < 0.7).take(3).map((t) => t.topic).toList(),
    };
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
