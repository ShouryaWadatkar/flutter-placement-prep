/// Course, branch and year options shared by profile, staff and admin screens.
library;

class Academics {
  static const courses = [
    'B.Tech / B.E.',
    'BCA',
    'B.Sc Computer Science',
    'M.Tech',
    'MCA',
  ];

  static const years = [
    '1st Year (Freshman)',
    '2nd Year (Sophomore)',
    '3rd Year (Junior)',
    '4th Year (Senior)',
  ];

  static const branches = [
    'Computer Science & Engineering',
    'Information Technology',
    'Electronics & Communication',
    'Electrical Engineering',
    'Mechanical Engineering',
    'Data Science & AI',
  ];

  /// Subject areas a faculty member can be responsible for.
  static const subjects = [
    'Quantitative Aptitude',
    'Logical Reasoning',
    'Verbal Ability',
    'Programming',
    'Data Structures',
    'Interview Skills',
    'Resume & Soft Skills',
  ];

  /// A batch is a branch and a year, e.g. "Computer Science & Engineering · 4th Year (Senior)".
  static String batch(String branch, String year) =>
      branch.isEmpty || year.isEmpty ? '' : '$branch · $year';

  /// All possible batches, branch by branch.
  static List<String> get allBatches => [
    for (final b in branches)
      for (final y in years) batch(b, y),
  ];

  /// "CSE · 4th Year" style short label for chips.
  static String shortBatch(String batch) {
    final parts = batch.split(' · ');
    if (parts.length != 2) return batch;
    return '${shortBranch(parts[0])} · ${parts[1].split(' (').first}';
  }

  static String shortBranch(String branch) => switch (branch) {
    'Computer Science & Engineering' => 'CSE',
    'Information Technology' => 'IT',
    'Electronics & Communication' => 'ECE',
    'Electrical Engineering' => 'EE',
    'Mechanical Engineering' => 'ME',
    'Data Science & AI' => 'DS & AI',
    _ => branch,
  };

  /// Splits a batch back into (branch, year).
  static (String, String) parseBatch(String batch) {
    final parts = batch.split(' · ');
    return parts.length == 2 ? (parts[0], parts[1]) : ('', '');
  }
}
