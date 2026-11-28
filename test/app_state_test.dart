import 'package:flutter_test/flutter_test.dart';
import 'package:placement_prep/core/validators.dart';
import 'package:placement_prep/models/user_data.dart';
import 'package:placement_prep/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

QuizAttempt attempt(
  DateTime date, {
  int correct = 5,
  int total = 10,
  Map<String, List<int>> topics = const {},
}) => QuizAttempt(
  kind: AttemptKind.test,
  title: 'Logical Reasoning',
  correct: correct,
  total: total,
  answered: total,
  seconds: 60,
  date: date,
  topics: topics,
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('starts logged out with onboarding unseen', () async {
    final s = await AppState.load();
    expect(s.isLoggedIn, isFalse);
    expect(s.onboardingSeen, isFalse);
  });

  test('sign-up, profile and attempts survive a restart', () async {
    final s = await AppState.load();
    await s.signUp(name: 'Asha Rao', email: 'Asha@Example.com');
    await s.updateProfile(s.profile!.copyWith(college: 'NIT', branch: 'CSE'));
    await s.addAttempt(attempt(DateTime.now(), correct: 8));

    final reloaded = await AppState.load();
    expect(reloaded.isLoggedIn, isTrue);
    expect(reloaded.onboardingSeen, isTrue);
    expect(reloaded.profile!.name, 'Asha Rao');
    expect(reloaded.profile!.email, 'asha@example.com');
    expect(reloaded.profile!.college, 'NIT');
    expect(reloaded.attempts.single.correct, 8);
  });

  test('each email keeps its own history', () async {
    final s = await AppState.load();
    await s.logIn('a@x.com');
    await s.addAttempt(attempt(DateTime.now()));
    await s.logOut();
    expect(s.isLoggedIn, isFalse);

    await s.logIn('b@x.com');
    expect(s.attempts, isEmpty);
    expect(s.profile!.name, 'B');
    await s.logOut();

    await s.logIn('a@x.com');
    expect(s.attempts.length, 1);
  });

  test('stats: average, best, readiness, questions today', () async {
    final s = await AppState.load();
    await s.logIn('a@x.com');
    final now = DateTime(2026, 5, 10, 12);
    await s.addAttempt(attempt(now, correct: 4));
    await s.addAttempt(attempt(now, correct: 9));
    expect(AppState.averagePercent(s.attempts), 65);
    expect(AppState.bestPercent(s.attempts), 90);
    expect(s.readinessPercent, 65);
    expect(s.questionsToday(now: now), 20);
  });

  test('streak counts consecutive days ending today or yesterday', () async {
    final s = await AppState.load();
    await s.logIn('a@x.com');
    final today = DateTime(2026, 5, 10, 9);
    expect(s.streakDays(now: today), 0);
    for (final d in [1, 2, 4]) {
      await s.addAttempt(attempt(today.subtract(Duration(days: d))));
    }
    expect(
      s.streakDays(now: today),
      2,
    ); // yesterday + the day before; gap at day 3
    await s.addAttempt(attempt(today));
    expect(s.streakDays(now: today), 3);
  });

  test('topic stats merge attempts and sort weakest first', () async {
    final s = await AppState.load();
    await s.logIn('a@x.com');
    await s.addAttempt(
      attempt(
        DateTime.now(),
        topics: {
          'Logical Reasoning: Clocks': [1, 2],
          'Coding: Debugging': [3, 3],
        },
      ),
    );
    await s.addAttempt(
      attempt(
        DateTime.now(),
        topics: {
          'Logical Reasoning: Clocks': [0, 2],
        },
      ),
    );
    final stats = s.topicStats();
    expect(stats.first.topic, 'Clocks');
    expect(stats.first.category, 'Logical Reasoning');
    expect(stats.first.accuracy, 0.25);
    expect(stats.last.isCoding, isTrue);
  });

  test('relativeDay', () {
    final now = DateTime(2026, 5, 10, 18);
    expect(relativeDay(DateTime(2026, 5, 10, 1), now: now), 'Today');
    expect(relativeDay(DateTime(2026, 5, 9, 23), now: now), 'Yesterday');
    expect(relativeDay(DateTime(2026, 5, 7), now: now), '3 days ago');
    expect(relativeDay(DateTime(2026, 4, 1), now: now), '1 Apr');
  });

  test('validators', () {
    expect(Validators.email('student@college.edu'), isNull);
    expect(Validators.email('student@college'), isNotNull);
    expect(Validators.password('1234567'), isNotNull);
    expect(Validators.password('12345678'), isNull);
    expect(Validators.confirm('a', 'b'), isNotNull);
    expect(Validators.name(' A '), isNotNull);
  });
}
