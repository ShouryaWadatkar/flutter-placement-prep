/// Question models loaded from the JSON files in `assets/data/`.
library;

class AptitudeQuestion {
  final String id;
  final String category;
  final String topic;
  final String difficulty;
  final String text;
  final List<String> options;
  final int correct;
  final String explanation;

  const AptitudeQuestion({
    this.id = '',
    required this.category,
    required this.topic,
    required this.difficulty,
    required this.text,
    required this.options,
    required this.correct,
    this.explanation = '',
  });

  factory AptitudeQuestion.fromJson(Map<String, dynamic> j) => AptitudeQuestion(
    id: (j['id'] as String?) ?? '',
    category: j['category'] as String,
    topic: j['topic'] as String,
    difficulty: j['difficulty'] as String,
    text: j['text'] as String,
    options: List<String>.from(j['options'] as List),
    correct: j['correct'] as int,
    explanation: (j['explanation'] as String?) ?? '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'topic': topic,
    'difficulty': difficulty,
    'text': text,
    'options': options,
    'correct': correct,
    'explanation': explanation,
  };
}

enum CodingMode {
  outputPrediction('output', 'Output Prediction'),
  debugging('debugging', 'Debugging'),
  completeCode('complete', 'Complete the Code'),
  arrangeCode('arrange', 'Arrange the Code');

  const CodingMode(this.key, this.label);
  final String key;
  final String label;

  static CodingMode fromKey(String key) =>
      values.firstWhere((m) => m.key == key);
  static CodingMode fromLabel(String label) => values.firstWhere(
    (m) => m.label == label,
    orElse: () => outputPrediction,
  );
}

class CodingQuestion {
  final String id;
  final String topic;
  final CodingMode mode;
  final String language;
  final String difficulty;
  final String prompt;
  final String code;
  final List<String> options;
  final int correct;

  /// For [CodingMode.arrangeCode]: the blocks in their correct order.
  final List<String> blocks;
  final String explanation;

  const CodingQuestion({
    this.id = '',
    this.topic = 'General',
    required this.mode,
    required this.language,
    required this.difficulty,
    required this.prompt,
    this.code = '',
    this.options = const [],
    this.correct = -1,
    this.blocks = const [],
    this.explanation = '',
  });

  bool get isArrange => mode == CodingMode.arrangeCode;

  factory CodingQuestion.fromJson(Map<String, dynamic> j) => CodingQuestion(
    id: (j['id'] as String?) ?? '',
    topic: (j['topic'] as String?) ?? 'General',
    mode: CodingMode.fromKey(j['mode'] as String),
    language: j['language'] as String,
    difficulty: j['difficulty'] as String,
    prompt: j['prompt'] as String,
    code: (j['code'] as String?) ?? '',
    options: List<String>.from((j['options'] as List?) ?? const []),
    correct: (j['correct'] as int?) ?? -1,
    blocks: List<String>.from((j['blocks'] as List?) ?? const []),
    explanation: (j['explanation'] as String?) ?? '',
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'topic': topic,
    'mode': mode.key,
    'language': language,
    'difficulty': difficulty,
    'prompt': prompt,
    if (!isArrange) 'code': code,
    if (!isArrange) 'options': options,
    if (!isArrange) 'correct': correct,
    if (isArrange) 'blocks': blocks,
    'explanation': explanation,
  };
}

/// What the student did on one coding question, for the result and review.
class CodingAnswer {
  final CodingQuestion question;

  /// Chosen option index (MCQ modes), or null if unanswered.
  final int? selected;

  /// Submitted order (Arrange the Code), or null if unanswered.
  final List<String>? order;
  final bool correct;

  const CodingAnswer({
    required this.question,
    this.selected,
    this.order,
    required this.correct,
  });

  bool get answered => selected != null || order != null;
}
