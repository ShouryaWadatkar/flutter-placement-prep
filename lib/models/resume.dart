/// The student's resume, saved per account.
library;

/// One entry in a list section (education, experience, project or certificate).
class ResumeEntry {
  /// Degree, job title, project name or certificate name.
  final String title;

  /// Institute, company, tech stack or issuer.
  final String subtitle;

  /// Year, period or score, e.g. "2022 – 2026 · CGPA 8.4".
  final String period;

  /// Bullet points or description, one per line.
  final String details;

  const ResumeEntry({
    this.title = '',
    this.subtitle = '',
    this.period = '',
    this.details = '',
  });

  List<String> get bullets => details
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  Map<String, dynamic> toJson() => {
    'title': title,
    'subtitle': subtitle,
    'period': period,
    'details': details,
  };

  factory ResumeEntry.fromJson(Map<String, dynamic> j) => ResumeEntry(
    title: j['title'] as String? ?? '',
    subtitle: j['subtitle'] as String? ?? '',
    period: j['period'] as String? ?? '',
    details: j['details'] as String? ?? '',
  );
}

enum ResumeSection {
  personal('Personal Information'),
  education('Education'),
  skills('Skills'),
  experience('Experience'),
  projects('Projects'),
  certifications('Certifications');

  const ResumeSection(this.label);
  final String label;
}

class ResumeData {
  final String name,
      email,
      phone,
      location,
      linkedIn,
      gitHub,
      portfolio,
      summary;
  final List<ResumeEntry> education, experience, projects, certifications;
  final List<String> skills;
  final DateTime? updated;

  const ResumeData({
    this.name = '',
    this.email = '',
    this.phone = '',
    this.location = '',
    this.linkedIn = '',
    this.gitHub = '',
    this.portfolio = '',
    this.summary = '',
    this.education = const [],
    this.experience = const [],
    this.projects = const [],
    this.certifications = const [],
    this.skills = const [],
    this.updated,
  });

  List<ResumeEntry> entries(ResumeSection s) => switch (s) {
    ResumeSection.education => education,
    ResumeSection.experience => experience,
    ResumeSection.projects => projects,
    ResumeSection.certifications => certifications,
    _ => const [],
  };

  ResumeData withEntries(ResumeSection s, List<ResumeEntry> list) => copyWith(
    education: s == ResumeSection.education ? list : null,
    experience: s == ResumeSection.experience ? list : null,
    projects: s == ResumeSection.projects ? list : null,
    certifications: s == ResumeSection.certifications ? list : null,
  );

  /// Complete / in progress / not added, per section.
  SectionStatus status(ResumeSection s) {
    switch (s) {
      case ResumeSection.personal:
        final filled = [
          name,
          email,
          phone,
          location,
        ].where((x) => x.trim().isNotEmpty).length;
        if (filled == 4 && summary.trim().isNotEmpty) {
          return SectionStatus.complete;
        }
        return filled + (summary.isEmpty ? 0 : 1) == 0
            ? SectionStatus.notAdded
            : SectionStatus.inProgress;
      case ResumeSection.skills:
        if (skills.length >= 5) return SectionStatus.complete;
        return skills.isEmpty
            ? SectionStatus.notAdded
            : SectionStatus.inProgress;
      default:
        return entries(s).isEmpty
            ? SectionStatus.notAdded
            : SectionStatus.complete;
    }
  }

  int get completedSections => ResumeSection.values
      .where((s) => status(s) == SectionStatus.complete)
      .length;

  /// 0–100: a simple ATS-style check of what recruiters scan for.
  ResumeScore get score {
    final checks = <(String, bool, int)>[
      (
        'Add your name, email and phone',
        [name, email, phone].every((x) => x.trim().isNotEmpty),
        15,
      ),
      (
        'Add a LinkedIn or GitHub link',
        linkedIn.isNotEmpty || gitHub.isNotEmpty,
        10,
      ),
      (
        'Write a summary of 20+ words',
        summary.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length >= 20,
        15,
      ),
      ('Add your education', education.isNotEmpty, 15),
      ('List at least 5 skills', skills.length >= 5, 15),
      ('Add at least 2 projects', projects.length >= 2, 15),
      (
        'Use numbers in results (e.g. "30% faster")',
        [
          ...experience,
          ...projects,
        ].any((e) => RegExp(r'\d').hasMatch(e.details)),
        10,
      ),
      (
        'Add experience or a certification',
        experience.isNotEmpty || certifications.isNotEmpty,
        5,
      ),
    ];
    return ResumeScore([
      for (final c in checks) (c.$1, c.$2),
    ], checks.where((c) => c.$2).fold(0, (s, c) => s + c.$3));
  }

  ResumeData copyWith({
    String? name,
    String? email,
    String? phone,
    String? location,
    String? linkedIn,
    String? gitHub,
    String? portfolio,
    String? summary,
    List<ResumeEntry>? education,
    List<ResumeEntry>? experience,
    List<ResumeEntry>? projects,
    List<ResumeEntry>? certifications,
    List<String>? skills,
    DateTime? updated,
  }) => ResumeData(
    name: name ?? this.name,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    location: location ?? this.location,
    linkedIn: linkedIn ?? this.linkedIn,
    gitHub: gitHub ?? this.gitHub,
    portfolio: portfolio ?? this.portfolio,
    summary: summary ?? this.summary,
    education: education ?? this.education,
    experience: experience ?? this.experience,
    projects: projects ?? this.projects,
    certifications: certifications ?? this.certifications,
    skills: skills ?? this.skills,
    updated: updated ?? this.updated,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'email': email,
    'phone': phone,
    'location': location,
    'linkedIn': linkedIn,
    'gitHub': gitHub,
    'portfolio': portfolio,
    'summary': summary,
    'education': education.map((e) => e.toJson()).toList(),
    'experience': experience.map((e) => e.toJson()).toList(),
    'projects': projects.map((e) => e.toJson()).toList(),
    'certifications': certifications.map((e) => e.toJson()).toList(),
    'skills': skills,
    'updated': updated?.toIso8601String(),
  };

  factory ResumeData.fromJson(Map<String, dynamic> j) {
    List<ResumeEntry> list(String k) => [
      for (final e in (j[k] as List?) ?? const [])
        ResumeEntry.fromJson(e as Map<String, dynamic>),
    ];
    return ResumeData(
      name: j['name'] as String? ?? '',
      email: j['email'] as String? ?? '',
      phone: j['phone'] as String? ?? '',
      location: j['location'] as String? ?? '',
      linkedIn: j['linkedIn'] as String? ?? '',
      gitHub: j['gitHub'] as String? ?? '',
      portfolio: j['portfolio'] as String? ?? '',
      summary: j['summary'] as String? ?? '',
      education: list('education'),
      experience: list('experience'),
      projects: list('projects'),
      certifications: list('certifications'),
      skills: List<String>.from((j['skills'] as List?) ?? const []),
      updated: j['updated'] == null
          ? null
          : DateTime.parse(j['updated'] as String),
    );
  }
}

enum SectionStatus {
  complete('Complete'),
  inProgress('In Progress'),
  notAdded('Not Added');

  const SectionStatus(this.label);
  final String label;
}

class ResumeScore {
  /// Each check and whether it passed.
  final List<(String, bool)> checks;
  final int value;
  const ResumeScore(this.checks, this.value);

  String get label => value >= 80
      ? 'Excellent'
      : value >= 60
      ? 'Good'
      : value >= 40
      ? 'Fair'
      : 'Needs work';
  List<String> get missing => [
    for (final c in checks)
      if (!c.$2) c.$1,
  ];
}
