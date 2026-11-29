import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../models/interview.dart';

/// Loads `assets/data/interview_questions.json` and picks questions for one interview.
class InterviewBank {
  InterviewBank({AssetBundle? bundle, Random? random})
    : _bundle = bundle ?? rootBundle,
      _random = random ?? Random();

  final AssetBundle _bundle;
  final Random _random;
  List<InterviewQuestion>? _all;

  static final instance = InterviewBank();

  Future<List<InterviewQuestion>> all() async => _all ??=
      (jsonDecode(
                await _bundle.loadString(
                  'assets/data/interview_questions.json',
                ),
              )
              as List)
          .map((e) => InterviewQuestion.fromJson(e as Map<String, dynamic>))
          .toList();

  /// Number of questions for a practice length in minutes.
  static int questionsFor(int minutes) => switch (minutes) {
    <= 5 => 3,
    <= 10 => 5,
    _ => 7,
  };

  /// Technical interviews use the role's questions; HR and system design use
  /// shared ones.
  Future<List<InterviewQuestion>> pick({
    required String role,
    required bool technical,
    required int count,
    bool systemDesign = false,
  }) async {
    final pool =
        (await all())
            .where(
              (q) => systemDesign
                  ? q.format == 'system-design'
                  : technical
                  ? (q.format == 'technical' && q.role == role)
                  : q.format == 'hr',
            )
            .toList()
          ..shuffle(_random);
    return pool.take(count).toList();
  }
}
