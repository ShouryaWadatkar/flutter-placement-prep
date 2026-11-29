# Placement Prep

*Prepare smarter. Get placed.*

A Flutter app for students preparing for campus placements. It covers aptitude tests, coding practice without a compiler, mock interviews, a resume builder and progress tracking.

## Features

| Area | What works |
|---|---|
| **Accounts & roles** | Real Firebase accounts: email + password (with email verification) or Google, password reset by email, and account deletion. Students sign up directly; officers and admins sign up through **STAFF PORTAL** on the log-in screen and wait for an admin to approve them. Admins change roles and deactivate accounts. |
| **Aptitude tests** | Quantitative, Logical Reasoning, Verbal and Technical tests, plus a mixed test. You pick the difficulty, number of questions and time limit. The test has a countdown timer, mark-for-review, a result breakdown and an answer review with explanations. A test is saved as you go: if the app closes or the network drops, Home and Tests offer to continue it. |
| **Coding practice** | Output Prediction, Debugging, Complete the Code and Arrange the Code (drag to reorder) in Python, Java, C++ and C#. You get instant feedback and an explanation for every question. |
| **Progress** | Quiz history, average and best scores, daily streak, daily goal, placement readiness, a score-trend chart and per-topic skill-gap analysis. An optional daily practice reminder (7 PM) can be switched on in Settings. |
| **Faculty (Placement Officer) app** | Dashboard (batch snapshot, students needing attention), Students (their own batches, search, branch filter, sort, student detail, **Add student**: create an account or move an existing student into one of their batches), Drives, Notices (shown on every student's Home), Reports. A batch is a branch and year, e.g. CSE · 4th Year. |
| **Admin app** | Dedicated **Admin login** (STAFF PORTAL → Admin login). Overview (students, faculty, average readiness, active this week, quick actions), Users (add and edit users, change role, deactivate, approve staff requests), **Faculty management** (subject areas, batches, batch load, status), **Student management** (readiness by course and batch, edit controls), Question Bank, Placement, Reports. |
| **Mock interviews** | Technical (per role), HR / Behavioral and System Design interviews. Questions are read aloud, answers are spoken (live transcription) or typed, and each answer gets clarity, pace (wpm), confidence, key-point coverage and a model answer. |
| **Resume** | Step-by-step builder, live strength score, ATS-style preview and PDF export. |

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

## Firebase

The app uses the Firebase project `placement-prep-2d9f6`. The connection files are committed, so `flutter run` works with no setup.

- **Data:** profiles, quiz and interview history and resumes sync to Firestore. Officers and admins see every real account, drives and notices live.
- **Security rules:** `firestore.rules`. Students only see their own data, staff need an admin's approval, and everyone needs a verified email. Deploy changes with `firebase deploy --only firestore:rules`.
- **The first admin:** nobody can approve staff until an admin exists. Sign up through STAFF PORTAL as Admin and verify your email. Then, in the Firebase console, open Firestore → `users` → your document, set `role` to `admin` and delete `requestedRole`. After that, approve other staff in the app under **Users → Staff requests**.
- **Google sign-in:** enable the Google provider in Firebase console → Authentication → Sign-in method. A release build for Android also needs its signing SHA-1 added to the Firebase Android app.
- **Web link:** https://placement-prep-2d9f6.web.app. To update it, run `flutter build web --release -O2` then `firebase deploy --only hosting`. Keep `-O2`: the default optimisation level (4) strips out Firebase's web setup, and the site falls back to device-only mode.
- **Device-only mode:** if Firebase can't start (for example in tests), the app keeps working with data saved on the phone, a demo campus of 36 students, and staff access codes from `lib/core/config.dart`.

## Limitations

- Mock interview scoring checks key points, length and filler words. It is not AI feedback.
- Coding questions are multiple choice; student code is not run.
- No push notifications for new drives or notices yet.
