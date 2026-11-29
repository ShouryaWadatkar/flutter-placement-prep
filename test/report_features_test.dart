import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:placement_prep/core/academics.dart';
import 'package:placement_prep/models/campus.dart';
import 'package:placement_prep/models/questions.dart';
import 'package:placement_prep/models/test_session.dart';
import 'package:placement_prep/screens/login_screen.dart';
import 'package:placement_prep/screens/staff/faculty_management_screen.dart';
import 'package:placement_prep/screens/staff/student_management_screen.dart';
import 'package:placement_prep/screens/test_question_screen.dart';
import 'package:placement_prep/state/app_state.dart';
import 'package:placement_prep/state/campus_store.dart';
import 'package:placement_prep/widgets/unfinished_test_banner.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<(AppState, CampusStore)> setup() async {
  SharedPreferences.setMockInitialValues({});
  final app = await AppState.load();
  return (app, CampusStore(app));
}

Widget wrap(AppState app, CampusStore campus, Widget child) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: app),
    ChangeNotifierProvider.value(value: campus),
  ],
  child: MaterialApp(home: child),
);

void tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

const _qs = [
  AptitudeQuestion(
    id: 't-1',
    category: 'Logical Reasoning',
    topic: 'Clocks',
    difficulty: 'Easy',
    text: 'Angle at 3:00?',
    options: ['90°', '60°', '45°', '30°'],
    correct: 0,
  ),
  AptitudeQuestion(
    id: 't-2',
    category: 'Logical Reasoning',
    topic: 'Series',
    difficulty: 'Easy',
    text: '2, 4, 8, ?',
    options: ['10', '12', '16', '18'],
    correct: 2,
  ),
];

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('batches', () {
    test('batch helpers', () {
      final b = Academics.batch(
        'Computer Science & Engineering',
        '4th Year (Senior)',
      );
      expect(Academics.shortBatch(b), 'CSE · 4th Year');
      expect(Academics.parseBatch(b), (
        'Computer Science & Engineering',
        '4th Year (Senior)',
      ));
      expect(Academics.allBatches.length, 24);
    });

    test('faculty see only their batches; admins see everyone', () async {
      final (app, campus) = await setup();
      await campus.setRole('priya.menon@demo.college.edu', UserRole.officer);
      await campus.setRole('admin@demo.college.edu', UserRole.admin);
      await app.logIn('priya.menon@demo.college.edu');
      expect(app.role, UserRole.officer);
      final mine = campus.myBatches.toSet();
      expect(mine, isNotEmpty);
      expect(campus.myStudents, isNotEmpty);
      expect(campus.myStudents.every((s) => mine.contains(s.batch)), isTrue);
      expect(campus.myStudents.length, lessThan(campus.students.length));
      final priya = campus.faculty.firstWhere((f) => f.name == 'Priya Menon');
      expect(campus.batchLoad(priya), campus.myStudents.length);

      await app.logOut();
      await app.logIn('admin@demo.college.edu');
      expect(campus.myBatches, isEmpty);
      expect(campus.myStudents.length, campus.students.length);
    });

    test('faculty add an existing student to their batch', () async {
      final (app, campus) = await setup();
      await campus.setRole('priya.menon@demo.college.edu', UserRole.officer);
      await app.logIn('priya.menon@demo.college.edu');
      final mine = campus.myBatches.first;
      final outsider = campus.students.firstWhere(
        (s) => !campus.myBatches.contains(s.batch),
      );
      expect(await campus.addToBatch(outsider, mine), isNull);
      final moved = campus.users.firstWhere((u) => u.email == outsider.email);
      expect(moved.batch, mine);
      expect(campus.myStudents.map((s) => s.email), contains(outsider.email));
    });
  });

  group('admin user management', () {
    test('create and edit accounts', () async {
      final (app, campus) = await setup();
      await app.logIn('admin@demo.college.edu');
      final before = campus.faculty.length;
      expect(
        await campus.createUser(
          const CampusUser(
            email: 'New.Faculty@x.com',
            name: 'Neha Shah',
            role: UserRole.officer,
            subjects: ['Programming'],
            batches: ['Information Technology · 3rd Year (Junior)'],
          ),
        ),
        isNull,
      );
      expect(campus.faculty.length, before + 1);
      final neha = campus.users.firstWhere(
        (u) => u.email == 'new.faculty@x.com',
      );
      expect(neha.subjects, ['Programming']);
      expect(
        await campus.createUser(neha),
        'An account with this email already exists.',
      );

      expect(
        await campus.updateUser(neha.copyWith(name: 'Neha S. Shah')),
        isNull,
      );
      expect(
        campus.users.firstWhere((u) => u.email == neha.email).name,
        'Neha S. Shah',
      );
    });

    test('dashboard metrics', () async {
      final (_, campus) = await setup();
      expect(campus.averageReadiness, inInclusiveRange(1, 100));
      expect(campus.activeThisWeek, greaterThan(0));
    });

    testWidgets('faculty and student management screens render', (
      tester,
    ) async {
      tall(tester);
      final (app, campus) = await setup();
      await app.logIn('admin@demo.college.edu');
      await tester.pumpWidget(
        wrap(app, campus, const FacultyManagementScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Priya Menon'), findsOneWidget);
      expect(find.textContaining('Batch load:'), findsWidgets);
      expect(find.text('Add faculty'), findsOneWidget);

      await tester.pumpWidget(
        wrap(app, campus, const StudentManagementScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.text('Add student'), findsOneWidget);
      expect(find.textContaining('placement-ready'), findsOneWidget);
    });
  });

  testWidgets('admin login turns away non-admins', (tester) async {
    tall(tester);
    final (app, campus) = await setup();
    await tester.pumpWidget(
      wrap(app, campus, const LoginScreen(adminOnly: true)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Admin Login'), findsOneWidget);
    expect(find.text('Sign Up'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'student@x.com');
    await tester.enterText(find.byType(TextField).last, 'password123');
    await tester.tap(find.text('Log In'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not an administrator'), findsOneWidget);
    expect(app.isLoggedIn, isFalse);
  });

  group('unfinished tests', () {
    test('session round-trips and expires', () async {
      final (app, _) = await setup();
      await app.logIn('s@x.com');
      final s = TestSession(
        category: 'Logical Reasoning',
        difficulty: 'Easy',
        timeMinutes: 10,
        questions: _qs,
        answers: {0: 0},
        flagged: {1},
        current: 1,
        secondsLeft: 420,
        savedAt: DateTime.now(),
      );
      await app.saveTestSession(s);
      final back = app.unfinishedTest!;
      expect(back.answers, {0: 0});
      expect(back.flagged, {1});
      expect(back.current, 1);
      expect(back.timeLeftText, '07:00');
      await app.clearTestSession();
      expect(app.unfinishedTest, isNull);

      await app.saveTestSession(
        TestSession.fromJson({
          ...s.toJson(),
          'savedAt': DateTime.now()
              .subtract(const Duration(days: 2))
              .toIso8601String(),
        }),
      );
      expect(app.unfinishedTest, isNull); // too old
    });

    testWidgets('a test in progress is saved and can be continued', (
      tester,
    ) async {
      tall(tester);
      final (app, campus) = await setup();
      await app.logIn('s@x.com');
      await tester.pumpWidget(
        wrap(
          app,
          campus,
          const TestQuestionScreen(
            category: 'Logical Reasoning',
            questions: _qs,
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('90°'));
      await tester.tap(find.text('Next'));
      await tester.pump();
      final saved = app.unfinishedTest!;
      expect(saved.answers, {0: 0});
      expect(saved.current, 1);

      // Leaving on purpose discards it; a closed app keeps it (simulated by
      // saving it again after the screen is gone).
      await tester.pumpWidget(
        wrap(app, campus, const Scaffold(body: UnfinishedTestBanner())),
      );
      expect(app.unfinishedTest, isNull);
      await app.saveTestSession(saved);
      await tester.pumpWidget(
        wrap(
          app,
          campus,
          const Scaffold(body: UnfinishedTestBanner(key: ValueKey(2))),
        ),
      );
      await tester.pump();
      expect(find.text('Unfinished test'), findsOneWidget);
      expect(find.textContaining('1/2 answered'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Question 2 of 2'), findsOneWidget);
    });
  });
}
