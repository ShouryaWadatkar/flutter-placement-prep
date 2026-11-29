import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:placement_prep/data/interview_bank.dart';
import 'package:placement_prep/models/interview.dart';
import 'package:placement_prep/models/user_data.dart';
import 'package:placement_prep/screens/interview_question_screen.dart';
import 'package:placement_prep/state/app_state.dart';
import 'package:placement_prep/state/campus_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const q = InterviewQuestion(
  id: 't',
  role: 'Software Engineer',
  format: 'technical',
  question: 'Stack vs queue?',
  keyPoints: [
    ['lifo', 'last in'],
    ['fifo', 'first in'],
    ['push', 'pop'],
    ['enqueue', 'dequeue'],
  ],
  modelAnswer: 'A stack is LIFO; a queue is FIFO.',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('scorer', () {
    test('covers key points case-insensitively and scores out of 100', () {
      final f = InterviewScorer.score(
        q,
        'A stack is LIFO so you Push and pop at the top, while a queue is FIFO.',
        duration: const Duration(seconds: 10),
        spoken: false,
      );
      expect(f.covered, [0, 1, 2]);
      expect(f.coverage, 0.75);
      expect(f.score, inInclusiveRange(55, 75));
      expect(f.wpm, isNull); // typed
      expect(f.paceLabel, 'Typed');
    });

    test('empty answer is skipped and scores 0', () {
      final f = InterviewScorer.score(
        q,
        '   ',
        duration: Duration.zero,
        spoken: true,
      );
      expect(f.skipped, isTrue);
      expect(f.score, 0);
      expect(f.overallLabel, 'Skipped');
    });

    test('filler words lower clarity and are counted', () {
      final f = InterviewScorer.score(
        q,
        'um so basically like a stack is um LIFO you know',
        duration: const Duration(seconds: 6),
        spoken: true,
      );
      expect(f.fillers, 5);
      expect(f.clarityLabel, isNot('Very Clear'));
    });

    test('pace comes from words per minute when spoken', () {
      final words = List.filled(130, 'word').join(' ');
      final f = InterviewScorer.score(
        q,
        words,
        duration: const Duration(minutes: 1),
        spoken: true,
      );
      expect(f.wpm, 130);
      expect(f.paceLabel, 'Optimal');
    });

    test('summary averages answers and counts skips as zero', () {
      final good = InterviewScorer.score(
        q,
        'stack lifo push pop queue fifo enqueue dequeue',
        duration: const Duration(seconds: 5),
        spoken: false,
      );
      final skip = InterviewScorer.score(
        q,
        '',
        duration: Duration.zero,
        spoken: false,
      );
      final s = InterviewSummary([good, skip]);
      expect(s.overall, (good.score / 2).round());
      expect(s.technicalDepth, 1.0); // only answered questions count
    });
  });

  group('bank', () {
    test(
      'every role and HR has enough questions for the longest interview',
      () async {
        final bank = InterviewBank();
        for (final role in [
          'Software Engineer',
          'Frontend Dev',
          'Data Analyst',
        ]) {
          expect(
            (await bank.pick(role: role, technical: true, count: 7)).length,
            7,
            reason: role,
          );
        }
        expect(
          (await bank.pick(role: 'Any', technical: false, count: 7)).length,
          7,
        );
        expect(
          (await bank.pick(
            role: 'Any',
            technical: true,
            systemDesign: true,
            count: 7,
          )).map((q) => q.format).toSet(),
          {'system-design'},
        );
        expect(InterviewBank.questionsFor(5), 3);
        expect(InterviewBank.questionsFor(15), 7);
      },
    );

    test('every question has key points and a model answer', () async {
      for (final x in await InterviewBank().all()) {
        expect(x.keyPoints, isNotEmpty, reason: x.question);
        expect(x.modelAnswer, isNotEmpty, reason: x.question);
      }
    });
  });

  testWidgets('typed interview: answer, see feedback, finish and save', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final app = await AppState.load();
    await app.logIn('a@x.com');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: app),
          ChangeNotifierProvider(create: (_) => CampusStore(app)),
        ],
        child: const MaterialApp(home: InterviewQuestionScreen(questions: [q])),
      ),
    );
    // The per-question countdown ticks every second, so pump a fixed time.
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }

    // No speech plugin in tests, so the screen falls back to typing.
    expect(find.text('YOUR TYPED ANSWER'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      'A stack is LIFO and a queue is FIFO.',
    );
    await tester.pump();
    await tester.tap(find.text('✓  Submit Answer'));
    await tester.pumpAndSettle();

    expect(find.text('KEY POINTS COVERED · 2/4'), findsOneWidget);
    expect(find.text('A stack is LIFO; a queue is FIFO.'), findsOneWidget);

    await tester.tap(find.text('See Results →'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('Interview Complete!'), findsOneWidget);
    final saved = app.attemptsOf(AttemptKind.interview).single;
    expect(saved.title, 'Technical Interview');
    expect(saved.answered, 1);
  });
}
