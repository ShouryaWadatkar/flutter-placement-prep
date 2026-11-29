import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:placement_prep/core/config.dart';
import 'package:placement_prep/data/question_bank.dart';
import 'package:placement_prep/models/campus.dart';
import 'package:placement_prep/models/questions.dart';
import 'package:placement_prep/models/user_data.dart';
import 'package:placement_prep/screens/main_shell.dart';
import 'package:placement_prep/screens/pending_approval_screen.dart';
import 'package:placement_prep/screens/profile_setup_screen.dart';
import 'package:placement_prep/screens/role_home.dart';
import 'package:placement_prep/screens/settings_screen.dart';
import 'package:placement_prep/screens/signup_screen.dart';
import 'package:placement_prep/screens/staff/staff_shell.dart';
import 'package:placement_prep/state/app_state.dart';
import 'package:placement_prep/state/campus_store.dart';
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

void usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  group('accounts and roles', () {
    test('sign-up stores the role and survives a restart', () async {
      final (app, _) = await setup();
      await app.signUp(name: 'Priya', email: 'p@x.com', role: UserRole.officer);
      final reloaded = await AppState.load();
      expect(reloaded.role, UserRole.officer);
    });

    test('admin role change applies on next login', () async {
      final (app, campus) = await setup();
      await app.signUp(name: 'Asha', email: 'a@x.com');
      await app.logOut();
      await campus.setRole('a@x.com', UserRole.officer);
      await app.logIn('a@x.com');
      expect(app.role, UserRole.officer);
    });

    test(
      'deactivated accounts cannot log in and are logged out on restart',
      () async {
        final (app, campus) = await setup();
        await app.logIn('a@x.com');
        await campus.setActive('a@x.com', false);
        final restarted = await AppState.load();
        expect(restarted.isLoggedIn, isFalse);
        expect(await restarted.logIn('a@x.com'), isNotNull);
        await campus.setActive('a@x.com', true);
        expect(await restarted.logIn('a@x.com'), isNull);
      },
    );

    test(
      'campus users = demo data + local accounts, with local quiz stats',
      () async {
        final (app, campus) = await setup();
        await app.signUp(name: 'Local Student', email: 'local@x.com');
        await app.addAttempt(
          QuizAttempt(
            kind: AttemptKind.test,
            title: 'Technical',
            correct: 8,
            total: 10,
            answered: 10,
            seconds: 60,
            date: DateTime.now(),
          ),
        );
        final me = campus.users.firstWhere((u) => u.email == 'local@x.com');
        expect(me.demo, isFalse);
        expect(me.aptitude, 80);
        expect(me.readiness, 80);
        expect(campus.students.length, greaterThan(30));
        expect(campus.users.where((u) => u.role == UserRole.admin), isNotEmpty);
      },
    );
  });

  group('drives and notices', () {
    test('eligibility uses readiness, branch and active status', () {
      final d = PlacementDrive(
        id: 'd',
        company: 'X',
        jobRole: 'Dev',
        packageLpa: 5,
        deadline: DateTime.now().add(const Duration(days: 3)),
        minReadiness: 60,
        branches: const ['Information Technology'],
      );
      const ok = CampusUser(
        email: 'a',
        name: 'A',
        branch: 'Information Technology',
        aptitude: 70,
        coding: 60,
      );
      expect(d.isEligible(ok), isTrue);
      expect(d.isEligible(ok.copyWith(active: false)), isFalse);
      expect(
        d.isEligible(
          const CampusUser(
            email: 'b',
            name: 'B',
            branch: 'Information Technology',
            aptitude: 40,
          ),
        ),
        isFalse,
      );
      expect(
        d.isEligible(
          const CampusUser(
            email: 'c',
            name: 'C',
            branch: 'Mechanical Engineering',
            aptitude: 90,
          ),
        ),
        isFalse,
      );
      expect(d.isEligible(ok.copyWith(role: UserRole.officer)), isFalse);
    });

    test('drives and notices are saved and reloaded', () async {
      final (app, campus) = await setup();
      final before = campus.drives.length;
      await campus.saveDrive(
        PlacementDrive(
          id: 'new',
          company: 'Acme',
          jobRole: 'Intern',
          packageLpa: 2,
          deadline: DateTime.now().add(const Duration(days: 1)),
        ),
      );
      await campus.saveAnnouncement(
        Announcement(
          id: 'n',
          title: 'Hi',
          body: 'Body',
          author: 'Me',
          date: DateTime.now(),
          pinned: true,
        ),
      );
      final again = CampusStore(app);
      expect(again.drives.length, before + 1);
      expect(again.announcements.first.id, 'n'); // pinned first
      await again.deleteDrive('new');
      expect(CampusStore(app).drives.length, before);
    });
  });

  test('question overlay edits, adds and deletes', () {
    const a = AptitudeQuestion(
      id: '1',
      category: 'C',
      topic: 'T',
      difficulty: 'Easy',
      text: 'old',
      options: ['a', 'b', 'c', 'd'],
      correct: 0,
    );
    const b = AptitudeQuestion(
      id: '2',
      category: 'C',
      topic: 'T',
      difficulty: 'Easy',
      text: 'gone',
      options: ['a', 'b', 'c', 'd'],
      correct: 0,
    );
    const edited = AptitudeQuestion(
      id: '1',
      category: 'C',
      topic: 'T',
      difficulty: 'Easy',
      text: 'new',
      options: ['a', 'b', 'c', 'd'],
      correct: 1,
    );
    const added = AptitudeQuestion(
      id: '3',
      category: 'C',
      topic: 'T',
      difficulty: 'Easy',
      text: 'added',
      options: ['a', 'b', 'c', 'd'],
      correct: 2,
    );
    const overlay = QuestionOverlay(
      aptitude: {'1': edited, '3': added},
      deleted: {'2'},
    );
    final out = overlay.apply([a, b], overlay.aptitude, (q) => q.id);
    expect(out.map((q) => q.text), ['new', 'added']);
  });

  test('question JSON round-trips', () {
    const c = CodingQuestion(
      id: 'x',
      topic: 'Loops',
      mode: CodingMode.arrangeCode,
      language: 'Python',
      difficulty: 'Easy',
      prompt: 'Order',
      blocks: ['a', 'b', 'c'],
    );
    final back = CodingQuestion.fromJson(c.toJson());
    expect(back.blocks, c.blocks);
    expect(back.mode, CodingMode.arrangeCode);
  });

  group('sign-up screen', () {
    Future<void> fill(WidgetTester tester, {String? code}) async {
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Priya Menon');
      await tester.enterText(fields.at(1), 'priya@x.com');
      await tester.enterText(fields.at(2), 'password1');
      await tester.enterText(fields.at(3), 'password1');
      if (code != null) await tester.enterText(fields.at(4), code);
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
    }

    testWidgets('officer needs the right access code', (tester) async {
      usePhoneSize(tester);
      final (app, campus) = await setup();
      await tester.pumpWidget(
        wrap(app, campus, const SignUpScreen(role: UserRole.officer)),
      );
      expect(find.text('Access Code'), findsOneWidget);

      await fill(tester, code: 'wrong');
      expect(
        find.text('Wrong access code for Placement Officer'),
        findsOneWidget,
      );
      expect(app.isLoggedIn, isFalse);

      await fill(tester, code: AccessCodes.officer);
      expect(app.role, UserRole.officer);
      expect(find.byType(StaffShell), findsOneWidget);
      expect(find.text('Hi, Priya'), findsOneWidget);
    });

    testWidgets('students have no access code field', (tester) async {
      usePhoneSize(tester);
      final (app, campus) = await setup();
      await tester.pumpWidget(wrap(app, campus, const SignUpScreen()));
      expect(find.text('Access Code'), findsNothing);
    });
  });

  testWidgets('admin shell shows its five tabs and they all render', (
    tester,
  ) async {
    usePhoneSize(tester);
    final (app, campus) = await setup();
    await app.signUp(
      name: 'Root Admin',
      email: 'root@x.com',
      role: UserRole.admin,
    );
    await tester.pumpWidget(
      wrap(app, campus, const StaffShell(role: UserRole.admin)),
    );
    await tester.pumpAndSettle();
    for (final tab in [
      'Overview',
      'Users',
      'Questions',
      'Placement',
      'Reports',
    ]) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
    expect(find.text('Readiness spread'), findsOneWidget);
  });

  testWidgets('officer shell tabs all render', (tester) async {
    usePhoneSize(tester);
    final (app, campus) = await setup();
    await app.signUp(
      name: 'Priya Menon',
      email: 'priya@x.com',
      role: UserRole.officer,
    );
    await tester.pumpWidget(
      wrap(app, campus, const StaffShell(role: UserRole.officer)),
    );
    await tester.pumpAndSettle();
    for (final tab in [
      'Dashboard',
      'Students',
      'Drives',
      'Notices',
      'Reports',
    ]) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });

  testWidgets('students see staff notices on Home', (tester) async {
    usePhoneSize(tester);
    final (app, campus) = await setup();
    await app.signUp(name: 'Asha Rao', email: 'asha@x.com');
    await campus.saveAnnouncement(
      Announcement(
        id: 'n1',
        title: 'Resume clinic Friday',
        body: 'Bring a printout.',
        author: 'Priya',
        date: DateTime.now(),
        pinned: true,
      ),
    );
    await tester.pumpWidget(wrap(app, campus, const MainShell()));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Resume clinic Friday'), 300);
    expect(find.text('From the Placement Office'), findsOneWidget);
  });

  group('staff approval, settings', () {
    test(
      'requested role survives JSON and routes to the waiting screen',
      () async {
        const p = UserProfile(
          name: 'Ravi',
          email: 'r@x.com',
          requestedRole: UserRole.officer,
        );
        final again = UserProfile.fromJson(p.toJson());
        expect(again.requestedRole, UserRole.officer);
        expect(again.awaitingApproval, isTrue);
        expect(
          again.copyWith(role: UserRole.officer).awaitingApproval,
          isFalse,
        );
        expect(again.copyWith(requestedRole: () => null).requestedRole, isNull);

        final (app, _) = await setup();
        await app.logIn('r@x.com');
        await app.updateProfile(
          app.profile!.copyWith(requestedRole: () => UserRole.officer),
        );
        expect(homeFor(app), isA<PendingApprovalScreen>());
      },
    );

    test('a brand-new student starts with profile setup', () async {
      final (app, _) = await setup();
      await app.logIn('new@x.com');
      expect(homeFor(app), isA<ProfileSetupScreen>());
      await app.updateProfile(
        app.profile!.copyWith(college: 'NIT', branch: 'CSE'),
      );
      expect(homeFor(app), isA<MainShell>());
    });

    test('device-only mode has no staff requests', () async {
      final (_, campus) = await setup();
      expect(campus.staffRequests, isEmpty);
    });

    test('deleting the account removes its data', () async {
      final (app, campus) = await setup();
      await app.logIn('gone@x.com');
      await app.saveResume(app.resume.copyWith(skills: ['Dart']));
      expect(await app.deleteAccount(), isNull);
      expect(app.isLoggedIn, isFalse);
      expect(
        app.localAccounts().map((a) => a.$1.email),
        isNot(contains('gone@x.com')),
      );
      expect(campus.users.where((u) => u.email == 'gone@x.com'), isEmpty);
    });

    testWidgets('settings has working items and no dead switches', (
      tester,
    ) async {
      usePhoneSize(tester);
      final (app, campus) = await setup();
      await app.logIn('s@x.com');
      await tester.pumpWidget(wrap(app, campus, const SettingsScreen()));
      await tester.pumpAndSettle();
      expect(find.byType(Switch), findsOneWidget); // the daily reminder
      await tester.tap(find.text('Privacy Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Delete my account'), findsOneWidget);
      Navigator.of(tester.element(find.text('Your data'))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Help & Support'));
      await tester.pumpAndSettle();
      expect(find.text("Why can't I log in?"), findsOneWidget);
    });
  });
}
