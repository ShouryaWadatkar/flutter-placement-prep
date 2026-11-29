import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:placement_prep/models/questions.dart';
import 'package:placement_prep/models/user_data.dart';
import 'package:placement_prep/screens/coding_practice_setup_screen.dart';
import 'package:placement_prep/screens/edit_profile_screen.dart';
import 'package:placement_prep/screens/performance_analytics_screen.dart';
import 'package:placement_prep/screens/profile_setup_screen.dart';
import 'package:placement_prep/screens/progress_history_screen.dart';
import 'package:placement_prep/screens/signup_screen.dart';
import 'package:placement_prep/screens/skill_gap_screen.dart';
import 'package:placement_prep/screens/test_question_screen.dart';
import 'package:placement_prep/screens/test_setup_screen.dart';
import 'package:placement_prep/state/app_state.dart';
import 'package:placement_prep/state/campus_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> loggedInState() async {
  SharedPreferences.setMockInitialValues({});
  final s = await AppState.load();
  await s.logIn('asha@x.com');
  return s;
}

Widget wrap(AppState state, Widget child) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: state),
    ChangeNotifierProvider(create: (_) => CampusStore(state)),
  ],
  child: MaterialApp(home: child),
);

QuizAttempt attempt({
  required int correct,
  required DateTime date,
  AttemptKind kind = AttemptKind.test,
  Map<String, List<int>> topics = const {},
}) => QuizAttempt(
  kind: kind,
  title: kind == AttemptKind.test ? 'Logical Reasoning' : 'Debugging',
  detail: 'Easy',
  correct: correct,
  total: 10,
  answered: 10,
  seconds: 120,
  date: date,
  topics: topics,
);

Future<AppState> stateWithHistory() async {
  final s = await loggedInState();
  final now = DateTime.now();
  await s.addAttempt(
    attempt(
      correct: 3,
      date: now.subtract(const Duration(days: 1)),
      topics: {
        'Logical Reasoning: Clocks': [1, 4],
      },
    ),
  );
  await s.addAttempt(
    attempt(
      correct: 9,
      date: now,
      kind: AttemptKind.coding,
      topics: {
        'Coding: Debugging': [9, 10],
      },
    ),
  );
  return s;
}

const _questions = [
  AptitudeQuestion(
    category: 'Logical Reasoning',
    topic: 'Clocks',
    difficulty: 'Easy',
    text: 'Angle at 3:00?',
    options: ['45°', '90°', '120°', '180°'],
    correct: 1,
    explanation: 'Quarter turn.',
  ),
  AptitudeQuestion(
    category: 'Logical Reasoning',
    topic: 'Series',
    difficulty: 'Easy',
    text: 'Next: 2, 4, 6, ?',
    options: ['7', '8', '9', '10'],
    correct: 1,
  ),
];

/// A tall window so bottom buttons are on screen. (Wide, because the test
/// font's glyphs are much wider than Inter's.)
void usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('aptitude test: answer, flag, submit, review', (tester) async {
    usePhoneSize(tester);
    final state = await loggedInState();
    await tester.pumpWidget(
      wrap(
        state,
        const TestQuestionScreen(
          category: 'Logical Reasoning',
          questions: _questions,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Question 1 of 2'), findsOneWidget);
    await tester.tap(find.text('90°'));
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.tap(find.text('Mark for review'));
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    // One unanswered + one flagged → confirmation dialog.
    expect(find.text('Submit test?'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Submit'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test Result'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    final saved = state.attempts.single;
    expect(saved.correct, 1);
    expect(saved.answered, 1);
    expect(saved.topics['Logical Reasoning: Clocks'], [1, 1]);

    await tester.tap(find.text('Review Answers →'));
    await tester.pumpAndSettle();
    expect(find.text('Quarter turn.'), findsOneWidget);
    expect(find.text('Not answered'), findsOneWidget);
  });

  testWidgets('history lists saved attempts', (tester) async {
    usePhoneSize(tester);
    final state = await stateWithHistory();
    await tester.pumpWidget(wrap(state, const ProgressHistoryScreen()));
    expect(find.text('Logical Reasoning'), findsOneWidget);
    expect(find.text('Debugging'), findsOneWidget);
    expect(find.text('60%'), findsOneWidget); // average of 30% and 90%
  });

  testWidgets('history shows an empty state', (tester) async {
    usePhoneSize(tester);
    final state = await loggedInState();
    await tester.pumpWidget(
      wrap(state, const ProgressHistoryScreen(kind: AttemptKind.coding)),
    );
    expect(find.text('No sessions yet'), findsOneWidget);
  });

  testWidgets('skill gap flags weak topics and recommends practice', (
    tester,
  ) async {
    usePhoneSize(tester);
    final state = await stateWithHistory();
    await tester.pumpWidget(wrap(state, const SkillGapScreen()));
    expect(find.text('1 need attention'), findsOneWidget);
    expect(find.text('Practice Clocks'), findsOneWidget);
    expect(find.text('Priority'), findsOneWidget);
    expect(find.text('Strong'), findsOneWidget);
  });

  testWidgets('analytics renders the chart and topic lists', (tester) async {
    usePhoneSize(tester);
    final state = await stateWithHistory();
    await tester.pumpWidget(wrap(state, const PerformanceAnalyticsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Score Trend'), findsOneWidget);
    expect(find.text('20'), findsOneWidget); // questions answered
    expect(find.text('Debugging'), findsOneWidget); // strongest
    expect(find.text('Clocks'), findsOneWidget); // needs improvement
  });

  testWidgets('analytics with no data shows a hint', (tester) async {
    usePhoneSize(tester);
    final state = await loggedInState();
    await tester.pumpWidget(wrap(state, const PerformanceAnalyticsScreen()));
    expect(find.text('No quizzes in this period yet.'), findsOneWidget);
  });

  testWidgets('sign-up validates and creates the account', (tester) async {
    usePhoneSize(tester);
    SharedPreferences.setMockInitialValues({});
    final state = await AppState.load();
    await tester.pumpWidget(wrap(state, const SignUpScreen()));

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Asha Rao');
    await tester.enterText(fields.at(1), 'asha@x.com');
    await tester.enterText(fields.at(2), 'password1');
    await tester.enterText(fields.at(3), 'password2');
    await tester.tap(find.text('Create Account'));
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(state.isLoggedIn, isFalse);

    await tester.enterText(fields.at(3), 'password1');
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();
    expect(state.profile!.name, 'Asha Rao');
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
  });

  testWidgets('edit profile saves changes', (tester) async {
    usePhoneSize(tester);
    final state = await loggedInState();
    await tester.pumpWidget(
      wrap(
        state,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EditProfileScreen()),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(2), 'NIT Trichy');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(state.profile!.college, 'NIT Trichy');
  });

  testWidgets('setup screens render', (tester) async {
    usePhoneSize(tester);
    final state = await loggedInState();
    await tester.pumpWidget(
      wrap(state, const TestSetupScreen(category: 'Technical')),
    );
    expect(find.text('Technical Test'), findsOneWidget);
    await tester.pumpWidget(
      wrap(state, const CodingPracticeSetupScreen(initialMode: 'Debugging')),
    );
    expect(find.text('Start Quiz'), findsOneWidget);
  });
}
