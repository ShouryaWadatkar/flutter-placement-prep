import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../models/questions.dart';

/// Loads questions from `assets/data/*.json` and picks a set for one quiz.
class QuestionBank {
  QuestionBank({AssetBundle? bundle, Random? random})
    : _bundle = bundle ?? rootBundle,
      _random = random ?? Random();

  final AssetBundle _bundle;
  final Random _random;
  List<AptitudeQuestion>? _aptitude;
  List<CodingQuestion>? _coding;

  static final instance = QuestionBank();

  /// Admin edits on top of the bundled questions (set by [CampusStore]).
  QuestionOverlay overlay = const QuestionOverlay();

  /// Bundled aptitude questions with admin edits applied.
  Future<List<AptitudeQuestion>> allAptitude() async {
    final base = _aptitude ??=
        (jsonDecode(
                  await _bundle.loadString(
                    'assets/data/aptitude_questions.json',
                  ),
                )
                as List)
            .map((e) => AptitudeQuestion.fromJson(e as Map<String, dynamic>))
            .toList();
    return overlay.apply(base, overlay.aptitude, (q) => q.id);
  }

  /// Bundled coding questions with admin edits applied.
  Future<List<CodingQuestion>> allCoding() async {
    final base = _coding ??=
        (jsonDecode(
                  await _bundle.loadString('assets/data/coding_questions.json'),
                )
                as List)
            .map((e) => CodingQuestion.fromJson(e as Map<String, dynamic>))
            .toList();
    return overlay.apply(base, overlay.coding, (q) => q.id);
  }

  /// Questions for an aptitude test. A null [category] means all categories.
  Future<List<AptitudeQuestion>> aptitude({
    String? category,
    String? difficulty,
    int count = 10,
  }) async {
    final pool = (await allAptitude())
        .where((q) => category == null || q.category == category)
        .toList();
    return pickQuestions(
      pool,
      (q) => q.difficulty == difficulty,
      count,
      _random,
    );
  }

  /// Questions for a coding quiz. Falls back to every language if [language] has none.
  Future<List<CodingQuestion>> coding({
    required CodingMode mode,
    String? language,
    String? difficulty,
    int count = 10,
  }) async {
    final byMode = (await allCoding()).where((q) => q.mode == mode).toList();
    final byLang = byMode.where((q) => q.language == language).toList();
    return pickQuestions(
      byLang.isEmpty ? byMode : byLang,
      (q) => q.difficulty == difficulty,
      count,
      _random,
    );
  }
}

/// Shuffles [pool] and returns up to [count] items, putting [preferred] ones first.
List<T> pickQuestions<T>(
  List<T> pool,
  bool Function(T) preferred,
  int count,
  Random random,
) {
  final first = pool.where(preferred).toList()..shuffle(random);
  final rest = pool.where((q) => !preferred(q)).toList()..shuffle(random);
  return [...first, ...rest].take(count).toList();
}

/// Questions an admin added or edited, and ids they deleted.
class QuestionOverlay {
  final Map<String, AptitudeQuestion> aptitude;
  final Map<String, CodingQuestion> coding;
  final Set<String> deleted;

  const QuestionOverlay({
    this.aptitude = const {},
    this.coding = const {},
    this.deleted = const {},
  });

  /// Replaces edited questions in place, drops deleted ones and appends new ones.
  List<T> apply<T>(
    List<T> base,
    Map<String, T> edits,
    String Function(T) idOf,
  ) {
    final baseIds = base.map(idOf).toSet();
    return [
      for (final q in base)
        if (!deleted.contains(idOf(q))) edits[idOf(q)] ?? q,
      for (final e in edits.entries)
        if (!baseIds.contains(e.key) && !deleted.contains(e.key)) e.value,
    ];
  }
}
