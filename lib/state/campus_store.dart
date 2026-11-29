import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/demo_campus.dart';
import '../data/question_bank.dart';
import '../models/campus.dart';
import '../models/questions.dart';
import '../models/user_data.dart';
import 'app_state.dart';

/// Campus-wide data for the Placement Officer and Admin apps: students,
/// drives, notices, roles and question-bank edits.
///
/// Without a server this is demo data plus accounts that signed in on this
/// device. Everything staff change is saved on the device.
class CampusStore extends ChangeNotifier {
  CampusStore(this._app) : _prefs = _app.prefs {
    _drives =
        _readList('campus:drives', PlacementDrive.fromJson) ??
        DemoCampus.drives();
    _notes =
        _readList('campus:notes', Announcement.fromJson) ??
        DemoCampus.announcements();
    _pushOverlay();
  }

  final AppState _app;
  final SharedPreferences _prefs;
  late List<PlacementDrive> _drives;
  late List<Announcement> _notes;
  static final _demoUsers = DemoCampus.users();

  // ─── Users ───────────────────────────────────────────────────────────────

  /// Demo accounts plus accounts used on this device, with admin changes applied.
  List<CampusUser> get users {
    final roles = _roleOverrides;
    final blocked = (_prefs.getStringList(AppState.kDeactivated) ?? const [])
        .toSet();
    final local = {
      for (final (p, a) in _app.localAccounts()) p.email: _fromLocal(p, a),
    };
    return [
        for (final u in _demoUsers)
          if (!local.containsKey(u.email)) u,
        ...local.values,
      ].map((u) {
        final role = roles[u.email];
        return u.copyWith(
          role: role == null ? null : UserRole.fromName(role),
          active: !blocked.contains(u.email),
        );
      }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  List<CampusUser> get students =>
      users.where((u) => u.role == UserRole.student).toList();

  CampusUser _fromLocal(UserProfile p, List<QuizAttempt> attempts) {
    final tests = attempts.where((a) => a.kind == AttemptKind.test).toList();
    final coding = attempts.where((a) => a.kind == AttemptKind.coding).toList();
    return CampusUser(
      email: p.email,
      name: p.name,
      role: p.role,
      college: p.college,
      branch: p.branch,
      year: p.year,
      aptitude: tests.isEmpty ? null : AppState.averagePercent(tests),
      coding: coding.isEmpty ? null : AppState.averagePercent(coding),
      quizzes: attempts.length,
      lastActive: attempts.isEmpty ? null : attempts.first.date,
      weakTopics: AppState.topicStatsOf(
        attempts,
      ).where((t) => t.accuracy < 0.7).take(3).map((t) => t.topic).toList(),
      demo: false,
    );
  }

  Map<String, String> get _roleOverrides {
    final raw = _prefs.getString(AppState.kRoleOverrides);
    return raw == null ? {} : Map<String, String>.from(jsonDecode(raw) as Map);
  }

  Future<void> setRole(String email, UserRole role) async {
    final m = _roleOverrides..[email] = role.name;
    await _prefs.setString(AppState.kRoleOverrides, jsonEncode(m));
    notifyListeners();
  }

  Future<void> setActive(String email, bool active) async {
    final set = (_prefs.getStringList(AppState.kDeactivated) ?? []).toSet();
    active ? set.remove(email) : set.add(email);
    await _prefs.setStringList(AppState.kDeactivated, set.toList());
    notifyListeners();
  }

  // ─── Drives ──────────────────────────────────────────────────────────────

  List<PlacementDrive> get drives => [..._drives]
    ..sort((a, b) {
      if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
      return a.deadline.compareTo(b.deadline);
    });

  List<CampusUser> eligibleFor(PlacementDrive d) =>
      students.where(d.isEligible).toList()
        ..sort((a, b) => (b.readiness ?? 0).compareTo(a.readiness ?? 0));

  Future<void> saveDrive(PlacementDrive d) async {
    _drives = [..._drives.where((x) => x.id != d.id), d];
    await _writeList('campus:drives', _drives.map((e) => e.toJson()));
  }

  Future<void> deleteDrive(String id) async {
    _drives = _drives.where((x) => x.id != id).toList();
    await _writeList('campus:drives', _drives.map((e) => e.toJson()));
  }

  // ─── Announcements ───────────────────────────────────────────────────────

  /// Pinned first, then newest first.
  List<Announcement> get announcements => [..._notes]
    ..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.date.compareTo(a.date);
    });

  Future<void> saveAnnouncement(Announcement n) async {
    _notes = [..._notes.where((x) => x.id != n.id), n];
    await _writeList('campus:notes', _notes.map((e) => e.toJson()));
  }

  Future<void> deleteAnnouncement(String id) async {
    _notes = _notes.where((x) => x.id != id).toList();
    await _writeList('campus:notes', _notes.map((e) => e.toJson()));
  }

  // ─── Question bank edits ─────────────────────────────────────────────────

  Future<void> saveAptitude(AptitudeQuestion q) async {
    final map = _readMap('campus:q:aptitude', AptitudeQuestion.fromJson)
      ..[q.id] = q;
    await _prefs.setString(
      'campus:q:aptitude',
      jsonEncode(map.map((k, v) => MapEntry(k, v.toJson()))),
    );
    await _restoreIfDeleted(q.id);
  }

  Future<void> saveCoding(CodingQuestion q) async {
    final map = _readMap('campus:q:coding', CodingQuestion.fromJson)
      ..[q.id] = q;
    await _prefs.setString(
      'campus:q:coding',
      jsonEncode(map.map((k, v) => MapEntry(k, v.toJson()))),
    );
    await _restoreIfDeleted(q.id);
  }

  Future<void> deleteQuestion(String id) async {
    final set = (_prefs.getStringList('campus:q:deleted') ?? []).toSet()
      ..add(id);
    await _prefs.setStringList('campus:q:deleted', set.toList());
    _pushOverlay();
    notifyListeners();
  }

  Future<void> _restoreIfDeleted(String id) async {
    final set = (_prefs.getStringList('campus:q:deleted') ?? []).toSet()
      ..remove(id);
    await _prefs.setStringList('campus:q:deleted', set.toList());
    _pushOverlay();
    notifyListeners();
  }

  void _pushOverlay() {
    QuestionBank.instance.overlay = QuestionOverlay(
      aptitude: _readMap('campus:q:aptitude', AptitudeQuestion.fromJson),
      coding: _readMap('campus:q:coding', CodingQuestion.fromJson),
      deleted: (_prefs.getStringList('campus:q:deleted') ?? const []).toSet(),
    );
  }

  /// New unique id for a question, drive or notice made on this device.
  static String newId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}';

  // ─── Storage helpers ─────────────────────────────────────────────────────

  List<T>? _readList<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    return (jsonDecode(raw) as List)
        .map((e) => fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> _writeList(
    String key,
    Iterable<Map<String, dynamic>> items,
  ) async {
    await _prefs.setString(key, jsonEncode(items.toList()));
    notifyListeners();
  }

  Map<String, T> _readMap<T>(
    String key,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final raw = _prefs.getString(key);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map).map(
      (k, v) => MapEntry(k as String, fromJson(v as Map<String, dynamic>)),
    );
  }
}
