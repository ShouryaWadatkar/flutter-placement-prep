/// Roles and campus-wide records used by the Placement Officer and Admin apps.
library;

enum UserRole {
  student('Student'),
  officer('Placement Officer'),
  admin('Admin');

  const UserRole(this.label);
  final String label;

  static UserRole fromName(String? name) =>
      values.firstWhere((r) => r.name == name, orElse: () => student);
}

/// One account as seen by staff: a student with their scores, or a staff member.
class CampusUser {
  /// Firebase user id; empty for demo and device-only accounts.
  final String uid;
  final String email;
  final String name;
  final UserRole role;
  final bool active;
  final String college;
  final String branch;
  final String year;

  /// Average scores in percent; null when the student has no quizzes yet.
  final int? aptitude;
  final int? coding;
  final int quizzes;
  final DateTime? lastActive;

  /// Weakest topics, weakest first.
  final List<String> weakTopics;

  /// False for accounts created on this device; true for built-in demo data.
  final bool demo;

  /// Staff role this account asked for at sign-up, waiting for an admin.
  final UserRole? requestedRole;

  const CampusUser({
    this.uid = '',
    required this.email,
    required this.name,
    this.role = UserRole.student,
    this.active = true,
    this.college = '',
    this.branch = '',
    this.year = '',
    this.aptitude,
    this.coding,
    this.quizzes = 0,
    this.lastActive,
    this.weakTopics = const [],
    this.demo = true,
    this.requestedRole,
  });

  /// Average of the aptitude and coding scores that exist.
  int? get readiness {
    final s = [aptitude, coding].whereType<int>().toList();
    if (s.isEmpty) return null;
    return (s.reduce((a, b) => a + b) / s.length).round();
  }

  CampusUser copyWith({UserRole? role, bool? active}) => CampusUser(
    uid: uid,
    email: email,
    name: name,
    role: role ?? this.role,
    active: active ?? this.active,
    college: college,
    branch: branch,
    year: year,
    aptitude: aptitude,
    coding: coding,
    quizzes: quizzes,
    lastActive: lastActive,
    weakTopics: weakTopics,
    demo: demo,
    requestedRole: requestedRole,
  );
}

/// A company recruitment drive posted by a placement officer.
class PlacementDrive {
  final String id;
  final String company;
  final String jobRole;
  final double packageLpa;
  final DateTime deadline;
  final int minReadiness;
  final List<String> branches; // empty = all branches
  final String notes;

  const PlacementDrive({
    required this.id,
    required this.company,
    required this.jobRole,
    required this.packageLpa,
    required this.deadline,
    this.minReadiness = 0,
    this.branches = const [],
    this.notes = '',
  });

  bool isEligible(CampusUser s) =>
      s.role == UserRole.student &&
      s.active &&
      (s.readiness ?? 0) >= minReadiness &&
      (branches.isEmpty || branches.contains(s.branch));

  bool get isOpen {
    final now = DateTime.now();
    return !deadline.isBefore(DateTime(now.year, now.month, now.day));
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'company': company,
    'jobRole': jobRole,
    'packageLpa': packageLpa,
    'deadline': deadline.toIso8601String(),
    'minReadiness': minReadiness,
    'branches': branches,
    'notes': notes,
  };

  factory PlacementDrive.fromJson(Map<String, dynamic> j) => PlacementDrive(
    id: j['id'] as String,
    company: j['company'] as String,
    jobRole: j['jobRole'] as String,
    packageLpa: (j['packageLpa'] as num).toDouble(),
    deadline: DateTime.parse(j['deadline'] as String),
    minReadiness: j['minReadiness'] as int? ?? 0,
    branches: List<String>.from(j['branches'] as List? ?? const []),
    notes: j['notes'] as String? ?? '',
  );
}

/// A notice posted by staff and shown on every student's Home screen.
class Announcement {
  final String id;
  final String title;
  final String body;
  final String author;
  final DateTime date;
  final bool pinned;

  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.author,
    required this.date,
    this.pinned = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'author': author,
    'date': date.toIso8601String(),
    'pinned': pinned,
  };

  factory Announcement.fromJson(Map<String, dynamic> j) => Announcement(
    id: j['id'] as String,
    title: j['title'] as String,
    body: j['body'] as String,
    author: j['author'] as String? ?? '',
    date: DateTime.parse(j['date'] as String),
    pinned: j['pinned'] as bool? ?? false,
  );
}
