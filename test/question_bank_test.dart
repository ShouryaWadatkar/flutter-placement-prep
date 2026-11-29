import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:placement_prep/data/question_bank.dart';
import 'package:placement_prep/models/questions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bank = QuestionBank(random: Random(1));

  group('aptitude_questions.json', () {
    test('every question is well formed', () async {
      final qs = await bank.allAptitude();
      expect(qs, isNotEmpty);
      for (final q in qs) {
        expect(q.options.length, 4, reason: q.text);
        expect(
          q.options.toSet().length,
          4,
          reason: 'duplicate option: ${q.text}',
        );
        expect(q.correct, inInclusiveRange(0, 3), reason: q.text);
        expect(
          ['Easy', 'Medium', 'Hard'],
          contains(q.difficulty),
          reason: q.text,
        );
        expect(q.explanation, isNotEmpty, reason: q.text);
      }
    });

    test('every category on the Tests tab has questions', () async {
      for (final c in [
        'Quantitative Aptitude',
        'Logical Reasoning',
        'Verbal Ability',
        'Technical',
      ]) {
        expect(await bank.aptitude(category: c), isNotEmpty, reason: c);
      }
    });

    test('filters by category and puts the chosen difficulty first', () async {
      final qs = await bank.aptitude(
        category: 'Logical Reasoning',
        difficulty: 'Medium',
        count: 30,
      );
      expect(qs.every((q) => q.category == 'Logical Reasoning'), isTrue);
      final firstOther = qs.indexWhere((q) => q.difficulty != 'Medium');
      final lastMedium = qs.lastIndexWhere((q) => q.difficulty == 'Medium');
      expect(firstOther == -1 || lastMedium < firstOther, isTrue);
    });

    test('respects the question count', () async {
      expect((await bank.aptitude(count: 5)).length, 5);
    });
  });

  group('coding_questions.json', () {
    test('every question is well formed', () async {
      final qs = await bank.allCoding();
      for (final q in qs) {
        if (q.isArrange) {
          expect(
            q.blocks.length,
            greaterThanOrEqualTo(3),
            reason: q.blocks.first,
          );
          expect(
            q.blocks.toSet().length,
            q.blocks.length,
            reason: 'duplicate block: ${q.blocks.first}',
          );
        } else {
          expect(q.code, isNotEmpty);
          expect(q.options.length, 4, reason: q.code);
          expect(q.options.toSet().length, 4, reason: q.code);
          expect(q.correct, inInclusiveRange(0, 3), reason: q.code);
        }
        if (q.mode == CodingMode.completeCode) expect(q.code, contains('___'));
      }
    });

    test('every mode has questions in every language', () async {
      for (final mode in CodingMode.values) {
        for (final lang in ['Python', 'Java', 'C++', 'C#']) {
          final qs = await bank.coding(mode: mode, language: lang);
          expect(qs, isNotEmpty, reason: '${mode.label} / $lang');
          expect(qs.every((q) => q.mode == mode && q.language == lang), isTrue);
        }
      }
    });

    test('every mode and language has a full 10-question quiz', () async {
      for (final mode in CodingMode.values) {
        for (final lang in ['Python', 'Java', 'C++', 'C#']) {
          final qs = await bank.coding(mode: mode, language: lang, count: 10);
          expect(qs.length, 10, reason: '${mode.label} / $lang');
        }
      }
    });

    test('every question has a topic and a unique id', () async {
      final all = await bank.allCoding();
      expect(all.every((q) => q.topic.isNotEmpty), isTrue);
      expect(all.map((q) => q.id).toSet().length, all.length);
      final apt = await bank.allAptitude();
      expect(apt.map((q) => q.id).toSet().length, apt.length);
    });

    test('unknown language falls back to all languages', () async {
      expect(
        await bank.coding(mode: CodingMode.debugging, language: 'Rust'),
        isNotEmpty,
      );
    });
  });

  test('pickQuestions puts preferred items first and caps the count', () {
    final picked = pickQuestions(
      [1, 2, 3, 4, 5, 6],
      (n) => n.isEven,
      4,
      Random(0),
    );
    expect(picked.length, 4);
    expect(picked.take(3).every((n) => n.isEven), isTrue);
  });
}
