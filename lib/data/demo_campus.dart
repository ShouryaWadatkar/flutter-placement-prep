import 'dart:math';

import '../models/campus.dart';
import '../models/user_data.dart';

/// Built-in sample data so the Placement Officer and Admin apps have a
/// realistic campus to show without a server. Generated from a fixed seed,
/// so it is the same on every device and every launch.
class DemoCampus {
  static const branches = [
    'Computer Science & Engineering',
    'Information Technology',
    'Electronics & Communication',
    'Electrical Engineering',
    'Mechanical Engineering',
    'Data Science & AI',
  ];

  static const years = ['3rd Year (Junior)', '4th Year (Senior)'];

  static const _first = [
    'Aarav',
    'Diya',
    'Rohan',
    'Ananya',
    'Kabir',
    'Isha',
    'Arjun',
    'Meera',
    'Vihaan',
    'Saanvi',
    'Aditya',
    'Kavya',
    'Reyansh',
    'Myra',
    'Krish',
    'Anika',
    'Dhruv',
    'Riya',
    'Ishaan',
    'Tara',
    'Atharv',
    'Navya',
    'Shaurya',
    'Pari',
    'Ayaan',
    'Aadhya',
    'Vivaan',
    'Sara',
    'Rudra',
    'Kiara',
    'Yash',
    'Zoya',
    'Om',
    'Nisha',
    'Laksh',
    'Avni',
  ];

  static const _last = [
    'Sharma',
    'Patel',
    'Iyer',
    'Reddy',
    'Nair',
    'Gupta',
    'Kulkarni',
    'Das',
    'Mehta',
    'Joshi',
    'Rao',
    'Singh',
    'Verma',
    'Menon',
    'Bose',
    'Khan',
  ];

  static const _topics = [
    'Probability',
    'Time & Work',
    'Percentages',
    'Syllogisms',
    'Blood Relations',
    'Grammar',
    'Loops',
    'Arrays',
    'Functions',
    'Strings',
    'OOP',
    'DBMS',
    'Operating Systems',
    'Data Structures',
  ];

  /// Profile for a demo campus account, or null for any other email.
  static UserProfile? accountFor(String email) {
    final u = users().where((u) => u.email == email).firstOrNull;
    if (u == null) return null;
    return UserProfile(
      name: u.name,
      email: u.email,
      college: u.college,
      branch: u.branch,
      year: u.year,
      role: u.role,
    );
  }

  static List<CampusUser> users() {
    final r = Random(2026);
    final now = DateTime.now();
    final students = <CampusUser>[];
    for (var i = 0; i < 36; i++) {
      final first = _first[i];
      final last = _last[r.nextInt(_last.length)];
      // Spread scores so the officer dashboard has strong, average and weak students.
      final base = 35 + r.nextInt(55);
      final noQuizzes = i % 11 == 10;
      final topics = [..._topics]..shuffle(r);
      students.add(
        CampusUser(
          email:
              '${first.toLowerCase()}.${last.toLowerCase()}@demo.college.edu',
          name: '$first $last',
          college: 'National Institute of Technology',
          branch: branches[i % branches.length],
          year: years[r.nextInt(years.length)],
          aptitude: noQuizzes ? null : (base + r.nextInt(15) - 5).clamp(10, 99),
          coding: noQuizzes ? null : (base + r.nextInt(25) - 12).clamp(10, 99),
          quizzes: noQuizzes ? 0 : 3 + r.nextInt(30),
          lastActive: noQuizzes
              ? null
              : now.subtract(
                  Duration(days: r.nextInt(14), hours: r.nextInt(20)),
                ),
          weakTopics: noQuizzes ? const [] : topics.take(3).toList(),
        ),
      );
    }
    return [
      ...students,
      const CampusUser(
        email: 'priya.menon@demo.college.edu',
        name: 'Priya Menon',
        role: UserRole.officer,
        college: 'National Institute of Technology',
        subjects: ['Quantitative Aptitude', 'Logical Reasoning'],
        batches: [
          'Computer Science & Engineering · 4th Year (Senior)',
          'Information Technology · 4th Year (Senior)',
        ],
      ),
      const CampusUser(
        email: 'rahul.desai@demo.college.edu',
        name: 'Rahul Desai',
        role: UserRole.officer,
        college: 'National Institute of Technology',
        subjects: ['Programming', 'Interview Skills'],
        batches: [
          'Computer Science & Engineering · 3rd Year (Junior)',
          'Electronics & Communication · 4th Year (Senior)',
        ],
      ),
      const CampusUser(
        email: 'admin@demo.college.edu',
        name: 'Campus Admin',
        role: UserRole.admin,
        college: 'National Institute of Technology',
      ),
    ];
  }

  static List<PlacementDrive> drives() {
    final today = DateTime.now();
    DateTime inDays(int d) =>
        DateTime(today.year, today.month, today.day).add(Duration(days: d));
    return [
      PlacementDrive(
        id: 'demo-drive-1',
        company: 'Infosys',
        jobRole: 'Systems Engineer',
        packageLpa: 3.6,
        deadline: inDays(6),
        minReadiness: 50,
        notes: 'Aptitude round, then technical + HR interview.',
      ),
      PlacementDrive(
        id: 'demo-drive-2',
        company: 'Zoho',
        jobRole: 'Software Developer',
        packageLpa: 7.2,
        deadline: inDays(12),
        minReadiness: 65,
        branches: const [
          'Computer Science & Engineering',
          'Information Technology',
          'Data Science & AI',
        ],
        notes: 'Two coding rounds. Strong problem solving expected.',
      ),
      PlacementDrive(
        id: 'demo-drive-3',
        company: 'L&T',
        jobRole: 'Graduate Engineer Trainee',
        packageLpa: 4.5,
        deadline: inDays(-3),
        minReadiness: 45,
        branches: const [
          'Electrical Engineering',
          'Mechanical Engineering',
          'Electronics & Communication',
        ],
      ),
    ];
  }

  static List<Announcement> announcements() {
    final now = DateTime.now();
    return [
      Announcement(
        id: 'demo-note-1',
        title: 'Mock test week starts Monday',
        body:
            'Every final-year student should finish at least one aptitude and one coding quiz each day this week.',
        author: 'Priya Menon',
        date: now.subtract(const Duration(days: 1)),
        pinned: true,
      ),
      Announcement(
        id: 'demo-note-2',
        title: 'Zoho drive registrations open',
        body:
            'Eligible CSE, IT and Data Science students can register until the deadline shown in Drives.',
        author: 'Rahul Desai',
        date: now.subtract(const Duration(days: 3)),
      ),
    ];
  }
}
