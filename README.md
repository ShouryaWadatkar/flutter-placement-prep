# Placement Prep

*Prepare smarter. Get placed.*

A Flutter app for students preparing for campus placements. It covers aptitude tests, coding practice without a compiler, mock interviews, a resume builder and progress tracking.

## Features

| Area | What works |
|---|---|
| **Accounts** | Sign up, log in and log out with form validation. Each email address has its own profile and history on the device. |
| **Aptitude tests** | Quantitative, Logical Reasoning, Verbal and Technical tests, plus a mixed test. You pick the difficulty, number of questions and time limit. The test has a countdown timer, mark-for-review, a result breakdown and an answer review with explanations. |
| **Coding practice** | Output Prediction, Debugging, Complete the Code and Arrange the Code (drag to reorder) in Python, Java, C++ and C#. You get instant feedback and an explanation for every question. |
| **Progress** | Quiz history, average and best scores, daily streak, daily goal, placement readiness, a score-trend chart and per-topic skill-gap analysis. |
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
  state/app_state.dart      App state (Provider) saved with shared_preferences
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

## Limitations

- **No backend.** Accounts and history live in `shared_preferences` on the device. The app checks the password's format but never stores or verifies it. Google sign-in shows a "not set up" message.
- Interview answers, AI feedback and the resume builder use placeholder data.
- The question bank is small: about 50 aptitude and 50 coding questions.

## Next steps

1. Firebase Auth + Firestore (or Supabase) for real accounts and cloud-synced history.
2. A larger question bank, possibly fetched from a server.
3. Speech-to-text and real scoring for mock interviews.
4. Save resume data to the profile and export it as a PDF.
