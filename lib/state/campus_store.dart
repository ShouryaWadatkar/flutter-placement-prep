import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/academics.dart';
import '../data/cloud.dart';
import '../data/demo_campus.dart';
import '../data/question_bank.dart';
import '../models/campus.dart';
import '../models/questions.dart';
import '../models/user_data.dart';
import 'app_state.dart';

/// Campus-wide data for the Placement Officer and Admin apps: students,
/// drives, notices, roles and question-bank edits.
///
/// With Firebase, drives, notices and question edits come live from Firestore
/// (cached on the device) and staff see every real account. Without it this
/// is demo data plus accounts that signed in on this device.
class CampusStore extends ChangeNotifier {
  CampusStore(this._app) : _prefs = _app.prefs {
    // With Firebase only real data is shown: no demo drives, notices or students.
    final demo = Cloud.instance == null;
    _drives =
        _readList('campus:drives', PlacementDrive.fromJson) ??
        (demo ? DemoCampus.drives() : []);
    _notes =
        _readList('campus:notes', Announcement.fromJson) ??
        (demo ? DemoCampus.announcements() : []);
    _pushOverlay();
    final cloud = Cloud.instance;
    if (cloud != null) {
      _authSub = cloud.auth.authStateChanges().listen(
        (u) => _syncCloud(cloud, u != null),
      );
      _app.addListener(_onAppChanged);
    }
  }

  final AppState _app;
  StreamSubscription<Object?>? _authSub;
  final _subs = <StreamSubscription<Object?>>[];
  StreamSubscription<Object?>? _usersSub;

  /// Every account in Firestore; empty until a staff member is signed in.
  List<CampusUser> _cloudUsers = [];

  void _syncCloud(Cloud cloud, bool signedIn) {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _usersSub?.cancel();
    _usersSub = null;
    _cloudUsers = [];
    if (!signedIn) return;
    _subs
      ..add(
        cloud.drives().listen((list) {
          _drives = list;
          _cache('campus:drives', list.map((e) => e.toJson()));
        }, onError: (_) {}),
      )
      ..add(
        cloud.notices().listen((list) {
          _notes = list;
          _cache('campus:notes', list.map((e) => e.toJson()));
        }, onError: (_) {}),
      )
      ..add(cloud.questionEdits().listen(_applyEdits, onError: (_) {}));
    _onAppChanged();
  }

  /// Staff can read every account; start listening once the role is known.
  void _onAppChanged() {
    final cloud = Cloud.instance;
    if (cloud == null || cloud.uid == null) return;
    final staff = _app.isLoggedIn && _app.role != UserRole.student;
    if (staff && _usersSub == null) {
      _usersSub = cloud.users().listen((list) {
        _cloudUsers = list;
        notifyListeners();
      }, onError: (_) {});
    } else if (!staff && _usersSub != null) {
      _usersSub!.cancel();
      _usersSub = null;
      _cloudUsers = [];
    }
  }

  void _applyEdits(List<Map<String, dynamic>> edits) {
    final apt = <String, dynamic>{}, code = <String, dynamic>{};
    final deleted = <String>[];
    for (final e in edits) {
      final id = e['id'] as String;
      switch (e['kind']) {
        case 'aptitude':
          apt[id] = e['question'];
        case 'coding':
          code[id] = e['question'];
        case 'deleted':
          deleted.add(id);
      }
    }
    _prefs
      ..setString('campus:q:aptitude', jsonEncode(apt))
      ..setString('campus:q:coding', jsonEncode(code))
      ..setStringList('campus:q:deleted', deleted);
    _pushOverlay();
    notifyListeners();
  }

  void _cache(String key, Iterable<Map<String, dynamic>> items) {
    _prefs.setString(key, jsonEncode(items.toList()));
    notifyListeners();
  }

  /// Sends a staff change to Firestore; the live listeners update the lists.
  static Future<void> _send(Future<void> Function(Cloud c) write) async {
    final c = Cloud.instance;
    if (c == null || c.uid == null) return;
    try {
      await write(c).timeout(const Duration(seconds: 10));
    } catch (_) {
      // Offline: the device copy is already saved and Firestore retries.
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _usersSub?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _app.removeListener(_onAppChanged);
    super.dispose();
  }

  final SharedPreferences _prefs;
  late List<PlacementDrive> _drives;
  late List<Announcement> _notes;
  static final _demoUsers = DemoCampus.users();

  // ─── Users ───────────────────────────────────────────────────────────────

  /// With Firebase: every real account. Without it: demo accounts plus
  /// accounts used on this device, with admin changes applied.
  List<CampusUser> get users {
    if (Cloud.instance != null) {
      return [..._cloudUsers]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    final roles = _roleOverrides;
    final blocked = (_prefs.getStringList(AppState.kDeactivated) ?? const [])
        .toSet();
    final demoByEmail = {for (final u in _demoUsers) u.email: u};
    final local = {
      for (final (p, a) in _app.localAccounts())
        p.email: _withDemoStaffInfo(_fromLocal(p, a), demoByEmail[p.email]),
    };
    final created = {for (final u in _createdLocally) u.email: u};
    final edits = _userEdits;
    return [
        for (final u in _demoUsers)
          if (!local.containsKey(u.email) && !created.containsKey(u.email)) u,
        for (final u in created.values)
          if (!local.containsKey(u.email)) u,
        ...local.values,
      ].map((u) {
        final role = roles[u.email];
        final e = edits[u.email];
        return u.copyWith(
          role: role == null ? null : UserRole.fromName(role),
          active: !blocked.contains(u.email),
          name: e?['name'] as String?,
          course: e?['course'] as String?,
          branch: e?['branch'] as String?,
          year: e?['year'] as String?,
          subjects: e?['subjects'] == null
              ? null
              : List<String>.from(e!['subjects'] as List),
          batches: e?['batches'] == null
              ? null
              : List<String>.from(e!['batches'] as List),
        );
      }).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// A demo faculty member who signs in on this device keeps their subject
  /// areas and batches.
  static CampusUser _withDemoStaffInfo(CampusUser u, CampusUser? demo) =>
      demo == null
      ? u
      : u.copyWith(subjects: demo.subjects, batches: demo.batches);

  List<CampusUser> get students =>
      users.where((u) => u.role == UserRole.student).toList();

  List<CampusUser> get faculty =>
      users.where((u) => u.role == UserRole.officer).toList();

  /// The signed-in staff member's own record.
  CampusUser? get me {
    final email = _app.profile?.email;
    return email == null
        ? null
        : users.where((u) => u.email == email).firstOrNull;
  }

  /// Batches assigned to the signed-in faculty member (empty for admins).
  List<String> get myBatches =>
      _app.role == UserRole.officer ? (me?.batches ?? const []) : const [];

  /// What a faculty member works with: students in their batches, or every
  /// student when no batch is assigned yet (and for admins).
  List<CampusUser> get myStudents {
    final batches = myBatches.toSet();
    if (batches.isEmpty) return students;
    return students.where((s) => batches.contains(s.batch)).toList();
  }

  /// Students in a faculty member's batches.
  int batchLoad(CampusUser faculty) {
    final b = faculty.batches.toSet();
    return students.where((s) => b.contains(s.batch)).length;
  }

  /// Average readiness of students who have taken a quiz.
  int? get averageReadiness {
    final r = students.map((s) => s.readiness).whereType<int>().toList();
    if (r.isEmpty) return null;
    return (r.reduce((a, b) => a + b) / r.length).round();
  }

  /// Students who took a quiz in the last 7 days.
  int get activeThisWeek {
    final since = DateTime.now().subtract(const Duration(days: 7));
    return students
        .where((s) => s.lastActive != null && s.lastActive!.isAfter(since))
        .length;
  }

  // ─── Editing and creating accounts ──────────────────────────────────────

  Map<String, Map<String, dynamic>> get _userEdits {
    final raw = _prefs.getString('campus:userEdits');
    if (raw == null) return {};
    return (jsonDecode(raw) as Map).map(
      (k, v) => MapEntry(k as String, Map<String, dynamic>.from(v as Map)),
    );
  }

  List<CampusUser> get _createdLocally => [
    for (final j
        in (jsonDecode(_prefs.getString('campus:created') ?? '[]') as List))
      CampusUser.fromJson(Map<String, dynamic>.from(j as Map)),
  ];

  /// Saves an admin's (or faculty's) changes to an account.
  Future<String?> updateUser(CampusUser u) async {
    if (u.uid.isNotEmpty) {
      final c = Cloud.instance;
      if (c == null) return 'No internet connection.';
      try {
        final fields = _app.role == UserRole.admin
            ? u.editableJson()
            : {'course': u.course, 'branch': u.branch, 'year': u.year};
        await c.updateUser(u.uid, fields).timeout(const Duration(seconds: 10));
      } catch (_) {
        return 'Could not save the changes. Check your connection.';
      }
      return null;
    }
    final edits = _userEdits..[u.email] = u.editableJson();
    await _prefs.setString('campus:userEdits', jsonEncode(edits));
    notifyListeners();
    return null;
  }

  /// Puts a student into one of the faculty member's batches.
  Future<String?> addToBatch(CampusUser student, String batch) {
    final (branch, year) = Academics.parseBatch(batch);
    return updateUser(student.copyWith(branch: branch, year: year));
  }

  /// Creates an account. With Firebase the person gets a verification email
  /// and a "set your password" email; without it the account is saved on
  /// this device. Returns an error message or null.
  Future<String?> createUser(CampusUser u) async {
    final email = u.email.trim().toLowerCase();
    if (users.any((x) => x.email == email)) {
      return 'An account with this email already exists.';
    }
    final c = Cloud.instance;
    if (c != null) {
      return c.createAccount(
        name: u.name.trim(),
        email: email,
        role: u.role,
        course: u.course,
        branch: u.branch,
        year: u.year,
        subjects: u.subjects,
        batches: u.batches,
      );
    }
    final list = [
      for (final x in _createdLocally) x.toJson(),
      CampusUser(
        email: email,
        name: u.name.trim(),
        role: u.role,
        course: u.course,
        branch: u.branch,
        year: u.year,
        subjects: u.subjects,
        batches: u.batches,
        demo: false,
      ).toJson(),
    ];
    await _prefs.setString('campus:created', jsonEncode(list));
    notifyListeners();
    return null;
  }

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

  /// Staff sign-ups waiting for an admin (Firebase only).
  List<CampusUser> get staffRequests =>
      users.where((u) => u.requestedRole != null && u.active).toList();

  Future<void> approve(CampusUser u) async {
    final role = u.requestedRole;
    if (role == null || u.uid.isEmpty) return;
    await _send((c) => c.setRole(u.uid, role));
  }

  Future<void> decline(CampusUser u) async {
    if (u.uid.isEmpty) return;
    await _send((c) => c.declineRequest(u.uid));
  }

  String _uidOf(String email) =>
      _cloudUsers.where((u) => u.email == email).firstOrNull?.uid ?? '';

  Future<void> setRole(String email, UserRole role) async {
    final uid = _uidOf(email);
    if (uid.isNotEmpty) await _send((c) => c.setRole(uid, role));
    final m = _roleOverrides..[email] = role.name;
    await _prefs.setString(AppState.kRoleOverrides, jsonEncode(m));
    notifyListeners();
  }

  Future<void> setActive(String email, bool active) async {
    final uid = _uidOf(email);
    if (uid.isNotEmpty) await _send((c) => c.setActive(uid, active));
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
    await _send((c) => c.saveDrive(d));
  }

  Future<void> deleteDrive(String id) async {
    _drives = _drives.where((x) => x.id != id).toList();
    await _writeList('campus:drives', _drives.map((e) => e.toJson()));
    await _send((c) => c.deleteDrive(id));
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
    await _send((c) => c.saveNotice(n));
  }

  Future<void> deleteAnnouncement(String id) async {
    _notes = _notes.where((x) => x.id != id).toList();
    await _writeList('campus:notes', _notes.map((e) => e.toJson()));
    await _send((c) => c.deleteNotice(id));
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
    await _send((c) => c.saveAptitude(q));
  }

  Future<void> saveCoding(CodingQuestion q) async {
    final map = _readMap('campus:q:coding', CodingQuestion.fromJson)
      ..[q.id] = q;
    await _prefs.setString(
      'campus:q:coding',
      jsonEncode(map.map((k, v) => MapEntry(k, v.toJson()))),
    );
    await _restoreIfDeleted(q.id);
    await _send((c) => c.saveCoding(q));
  }

  Future<void> deleteQuestion(String id) async {
    final set = (_prefs.getStringList('campus:q:deleted') ?? []).toSet()
      ..add(id);
    await _prefs.setStringList('campus:q:deleted', set.toList());
    _pushOverlay();
    notifyListeners();
    await _send((c) => c.deleteQuestion(id));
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
