# Placement Prep

*Prepare smarter. Get placed.*

A Flutter app for students preparing for campus placements. It covers aptitude tests, coding practice without a compiler, mock interviews, a resume builder and progress tracking.

## Features

| Area | What works |
|---|---|
| **Accounts & roles** | Sign up as **Student**, **Placement Officer** or **Admin** (staff need an access code). Log in and log out with form validation. Each email has its own profile and history on the device. Admins can change roles and deactivate accounts. |
| **Aptitude tests** | Quantitative, Logical Reasoning, Verbal and Technical tests, plus a mixed test. You pick the difficulty, number of questions and time limit. The test has a countdown timer, mark-for-review, a result breakdown and an answer review with explanations. |
| **Coding practice** | Output Prediction, Debugging, Complete the Code and Arrange the Code (drag to reorder) in Python, Java, C++ and C#. You get instant feedback and an explanation for every question. |
| **Progress** | Quiz history, average and best scores, daily streak, daily goal, placement readiness, a score-trend chart and per-topic skill-gap analysis. |
| **Placement Officer app** | Dashboard (batch snapshot, students needing attention), Students (search, branch filter, sort, student detail), Drives (post company drives with package, deadline, minimum readiness and branches; see who is eligible), Notices (shown on every student's Home), Reports (readiness spread chart, branch averages, common weak topics). |
| **Admin app** | Overview (users per role, quizzes, question counts), Users (change role, deactivate), Question Bank (add, edit and delete aptitude and coding questions), Placement (all officer tools), Reports. |
| **Interview / Resume** | UI flows only. These screens still use sample content. |

## Running it

```bash
flutter pub get
flutter run            # pick a device: Android, iOS, web, Windows…
flutter test --coverage   # unit + widget tests (CI requires ≥ 60% line coverage)
flutter analyze
dart format lib test      # CI fails on unformatted code
```

Requires Flutter ≥ 3.44 (Dart ≥ 3.12). CI pins Flutter 3.44.4. To change it, edit `FLUTTER_VERSION` in `.github/workflows/ci.yml`.
Platform minimums: Android SDK 24 (targets 36), iOS 14.0.

## Project structure

```
lib/
  main.dart                 App entry, splash, decides onboarding / login / home
  core/
    theme.dart              Colours and ThemeData
    widgets.dart            Shared widgets (buttons, fields, MCQ option, code block…)
    quiz_scaffold.dart      Layout, timer and feedback card shared by every quiz
    validators.dart         Email / password / name checks
  data/question_bank.dart   Loads questions from JSON and picks a set for a quiz
  models/
    questions.dart          AptitudeQuestion, CodingQuestion, CodingMode
    user_data.dart          UserProfile, QuizAttempt, TopicStat
  state/app_state.dart      Signed-in user, roles and quiz history (Provider + shared_preferences)
  state/campus_store.dart   Staff data: students, drives, notices, role changes, question edits
  data/demo_campus.dart     Built-in demo campus for the staff apps
  screens/staff/            Placement Officer and Admin screens
  screens/                  One file per screen
assets/
  data/                     aptitude_questions.json, coding_questions.json
  figma_screens/            Design references (not bundled into the app)
test/                       Question-bank, state and widget tests
```

## Adding questions

Edit the JSON files in `assets/data/`. You don't need to change any code.

- **Aptitude:** `category`, `topic`, `difficulty` (`Easy` / `Medium` / `Hard`), `text`, four `options`, `correct` (0-based index) and `explanation`.
- **Coding:** `mode` (`output` / `debugging` / `complete` / `arrange`), `language`, `difficulty`, `prompt` and `explanation`.
  - The first three modes also need `code`, four `options` and `correct`. In `complete` mode, mark the blank with `___`.
  - `arrange` mode needs `blocks` listed in the correct order. Use blocks that have only one valid order.

`flutter test` checks that every question is well formed: 4 unique options, a valid answer index, and so on.

## Staff access codes

| Role | Access code |
|---|---|
| Placement Officer | `TPO-2026` |
| Admin | `ADMIN-2026` |

Change them in `lib/core/config.dart`. Because they ship inside the app they only keep casual users out; see Limitations.

## Limitations

- **No backend.** Accounts and history live in `shared_preferences` on the device. The app checks the password's format but never stores or verifies it. Google sign-in shows a "not set up" message.
- **Staff data is a demo campus.** Officers and admins see 36 built-in sample students, 3 drives and 2 notices, plus any real accounts that signed in on the same phone. Drives, notices, role changes and question edits are saved on that phone only. Sharing them between devices needs a server.
- **Access codes are not real security.** Anyone who reads the source can find them, and role checks happen on the device. With a backend, roles must be enforced on the server.
- Interview answers, AI feedback and the resume builder use placeholder data.
- The question bank is small: about 50 aptitude and 50 coding questions.

## Next steps

1. Firebase Auth + Firestore (or Supabase) for real accounts and cloud-synced history.
2. A larger question bank, possibly fetched from a server.
3. Speech-to-text and real scoring for mock interviews.
4. Save resume data to the profile and export it as a PDF.
