import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:placement_prep/data/resume_pdf.dart';
import 'package:placement_prep/models/resume.dart';
import 'package:placement_prep/screens/resume_builder_screen.dart';
import 'package:placement_prep/state/app_state.dart';
import 'package:placement_prep/state/campus_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const full = ResumeData(
  name: 'Asha Rao',
  email: 'asha@x.com',
  phone: '+91 90000 00000',
  location: 'Pune',
  gitHub: 'github.com/asha',
  summary:
      'Final-year CSE student who loves building mobile apps, with strong data structures skills and two shipped Flutter projects used by real students.',
  education: [
    ResumeEntry(
      title: 'B.Tech CSE',
      subtitle: 'NIT',
      period: '2022 – 2026 · CGPA 8.4',
    ),
  ],
  skills: ['Dart', 'Flutter', 'Java', 'SQL', 'Git'],
  projects: [
    ResumeEntry(
      title: 'Placement Prep',
      subtitle: 'Flutter',
      details: 'Used by 300 students\nCut quiz load time by 40%',
    ),
    ResumeEntry(title: 'Expense Tracker', subtitle: 'Kotlin'),
  ],
  certifications: [
    ResumeEntry(title: 'DSA Specialization', subtitle: 'Coursera'),
  ],
);

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  test('section status', () {
    const empty = ResumeData();
    expect(empty.status(ResumeSection.personal), SectionStatus.notAdded);
    expect(empty.status(ResumeSection.skills), SectionStatus.notAdded);
    expect(
      const ResumeData(skills: ['a', 'b']).status(ResumeSection.skills),
      SectionStatus.inProgress,
    );
    expect(full.status(ResumeSection.personal), SectionStatus.complete);
    expect(full.status(ResumeSection.experience), SectionStatus.notAdded);
    expect(full.completedSections, 5);
  });

  test('score passes every check for a complete resume', () {
    expect(full.score.value, 100);
    expect(full.score.missing, isEmpty);
    expect(full.score.label, 'Excellent');
    final weak = const ResumeData(name: 'A').score;
    expect(weak.value, lessThan(40));
    expect(weak.missing, contains('List at least 5 skills'));
  });

  test('JSON round-trip and per-user storage', () async {
    SharedPreferences.setMockInitialValues({});
    final app = await AppState.load();
    await app.logIn('asha@x.com');
    expect(
      app.resume.email,
      'asha@x.com',
    ); // new resume starts with the account email
    await app.saveResume(full);
    final again = (await AppState.load()).resume;
    expect(again.projects.first.bullets, [
      'Used by 300 students',
      'Cut quiz load time by 40%',
    ]);
    expect(again.updated, isNotNull);
    await app.logOut();
    await app.logIn('other@x.com');
    expect(app.resume.projects, isEmpty);
  });

  test('builds a real PDF', () async {
    final bytes = await buildResumePdf(full);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    expect(bytes.length, greaterThan(1000));
  });

  testWidgets('builder shows live completion', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final app = await AppState.load();
    await app.logIn('asha@x.com');
    await app.saveResume(full);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: app),
          ChangeNotifierProvider(create: (_) => CampusStore(app)),
        ],
        child: const MaterialApp(home: ResumeBuilderScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('5 of 6 Completed'), findsOneWidget);
    expect(find.text('Not Added'), findsOneWidget); // experience
  });
}
