import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:placement_prep/main.dart';
import 'package:placement_prep/models/questions.dart';
import 'package:placement_prep/screens/coding_quiz_screen.dart';
import 'package:placement_prep/screens/login_screen.dart';
import 'package:placement_prep/state/app_state.dart';
import 'package:placement_prep/state/campus_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> freshState([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues(prefs);
  return AppState.load();
}

Widget wrap(AppState state, Widget child) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: state),
    ChangeNotifierProvider(create: (_) => CampusStore(state)),
  ],
  child: MaterialApp(home: child),
);

void main() {
  // Fonts are fetched over the network at runtime; tests use the fallback font.
  GoogleFonts.config.allowRuntimeFetching = false;

  testWidgets('first launch goes from splash to onboarding', (tester) async {
    final state = await freshState();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const PlacementPrepApp(),
      ),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
  });

  testWidgets('login shows errors for bad input and signs in with good input', (
    tester,
  ) async {
    final state = await freshState();
    await tester.pumpWidget(wrap(state, const LoginScreen()));

    await tester.tap(find.text('Log In'));
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Password must be at least 8 characters'), findsOneWidget);
    expect(state.isLoggedIn, isFalse);

    await tester.enterText(
      find.byType(TextField).at(0),
      'asha.rao@college.edu',
    );
    await tester.enterText(find.byType(TextField).at(1), 'password123');
    await tester.tap(find.text('Log In'));
    await tester.pump();
    expect(state.isLoggedIn, isTrue);
    expect(state.profile!.name, 'Asha Rao');
  });

  testWidgets('coding quiz checks answers and saves the attempt', (
    tester,
  ) async {
    final state = await freshState();
    await state.logIn('a@x.com');
    const questions = [
      CodingQuestion(
        mode: CodingMode.outputPrediction,
        language: 'Python',
        difficulty: 'Easy',
        prompt: 'What is printed?',
        code: 'print(1 + 1)',
        options: ['1', '2', '3', '11'],
        correct: 1,
        explanation: 'One plus one.',
      ),
      CodingQuestion(
        mode: CodingMode.outputPrediction,
        language: 'Python',
        difficulty: 'Easy',
        prompt: 'What is printed?',
        code: 'print(2 * 3)',
        options: ['5', '6', '8', '23'],
        correct: 1,
      ),
    ];
    await tester.pumpWidget(
      wrap(
        state,
        const CodingQuizScreen(
          mode: CodingMode.outputPrediction,
          questions: questions,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Question 1 of 2'), findsOneWidget);
    await tester.tap(find.text('2'));
    await tester.pump();
    await tester.tap(find.text('Submit Answer'));
    await tester.pump();
    expect(find.text('Correct!'), findsOneWidget);
    expect(find.text('One plus one.'), findsOneWidget);

    await tester.tap(find.text('Next Question'));
    await tester.pump();
    await tester.tap(find.text('5')); // wrong
    await tester.pump();
    await tester.tap(find.text('Submit Answer'));
    await tester.pump();
    expect(find.text('Not quite'), findsOneWidget);

    await tester.tap(find.text('See Result'));
    await tester.pumpAndSettle();
    expect(find.text('Quiz Complete'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget); // accuracy ring
    expect(state.attempts.single.correct, 1);
    expect(state.attempts.single.total, 2);
  });

  testWidgets('students sign up directly; staff roles only via Staff Portal', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = await freshState();
    await tester.pumpWidget(wrap(state, const LoginScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsWidgets);
    expect(find.text('Access Code'), findsNothing);
    expect(find.text('Admin'), findsNothing);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('STAFF PORTAL'));
    await tester.pumpAndSettle();
    expect(find.text('Staff sign-up'), findsOneWidget);
    expect(find.text('Placement Officer'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('Student'), findsNothing);
  });
}
