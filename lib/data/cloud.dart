import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';
import '../models/campus.dart';
import '../models/questions.dart';
import '../models/resume.dart';
import '../models/user_data.dart';

/// Firebase Auth + Firestore. When Firebase can't start (tests, unsupported
/// platform) [Cloud.instance] stays null and the app runs on local data only.
///
/// Firestore layout:
///   users/{uid}                 profile, role, active, score summary
///   users/{uid}/attempts/{id}   finished quizzes and interviews
///   users/{uid}/private/resume  the student's resume
///   drives/{id}, notices/{id}   posted by staff, read by everyone
///   questionEdits/{id}          admin changes to the question bank
///
/// Everyone signs up as a student. Officer and admin sign-ups store a
/// `requestedRole` that an admin approves in Manage Users. The very first
/// admin is made by setting `role: "admin"` on their user document in the
/// Firebase console.
class Cloud {
  Cloud._(this.auth, this.db);

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  static Cloud? instance;

  /// `flutter run --dart-define=DEMO=true` skips Firebase and shows the demo
  /// campus (for presentations and report screenshots).
  static const demoMode = bool.fromEnvironment('DEMO');

  static Future<void> init() async {
    if (demoMode) {
      instance = null;
      return;
    }
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      ).timeout(const Duration(seconds: 20));
      instance = Cloud._(FirebaseAuth.instance, FirebaseFirestore.instance);
    } catch (e) {
      debugPrint('Firebase unavailable, using device-only mode: $e');
      instance = null;
    }
  }

  String? get uid => auth.currentUser?.uid;
  DocumentReference<Map<String, dynamic>> _user(String uid) =>
      db.collection('users').doc(uid);

  // ─── Auth ────────────────────────────────────────────────────────────────

  /// Creates the account and its profile, sends the verification email and
  /// signs out: the user logs in after clicking the link. Returns an error
  /// message or null.
  Future<String?> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    try {
      final cred = await auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = cred.user!;
      try {
        await _user(user.uid).set({
          'name': name,
          'email': email,
          'role': 'student',
          'active': true,
          if (role != UserRole.student) 'requestedRole': role.name,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } on FirebaseException {
        await user.delete(); // don't leave an account without a profile
        rethrow;
      }
      await user.updateDisplayName(name);
      await user.sendEmailVerification();
      await auth.signOut();
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e);
    } on FirebaseException catch (e) {
      return 'Could not create the account (${e.code}).';
    }
  }

  /// Signs in and returns the stored profile, or an error message.
  Future<(Map<String, dynamic>?, String?)> logIn(
    String email,
    String password,
  ) async {
    try {
      final cred = await auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = cred.user!;
      if (!user.emailVerified) {
        try {
          await user.sendEmailVerification();
        } on FirebaseAuthException {
          // Sent a moment ago: the earlier link still works.
        }
        await auth.signOut();
        return (
          null,
          'Verify your email first. We sent a link to $email (check spam too), then log in again.',
        );
      }
      return _profileFor(user);
    } on FirebaseAuthException catch (e) {
      return (null, _authMessage(e));
    } on FirebaseException catch (e) {
      return (null, 'Could not sign in (${e.code}).');
    }
  }

  /// Google accounts are already verified; new ones become students.
  /// An empty error means the user closed the Google window.
  Future<(Map<String, dynamic>?, String?)> logInWithGoogle() async {
    try {
      final provider = GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      final cred = kIsWeb
          ? await auth.signInWithPopup(provider)
          : await auth.signInWithProvider(provider);
      return _profileFor(cred.user!);
    } on FirebaseAuthException catch (e) {
      const cancelled = {
        'popup-closed-by-user',
        'cancelled-popup-request',
        'canceled',
        'web-context-canceled',
      };
      if (cancelled.contains(e.code)) return (null, '');
      return (null, _authMessage(e));
    } on FirebaseException catch (e) {
      return (null, 'Could not sign in (${e.code}).');
    }
  }

  Future<(Map<String, dynamic>?, String?)> _profileFor(User user) async {
    final email = (user.email ?? '').toLowerCase();
    final data = (await _user(user.uid).get()).data();
    if (data == null) {
      // First sign-in with Google, or an account made in the console.
      final profile = <String, dynamic>{
        'name': user.displayName ?? email.split('@').first,
        'email': email,
        'role': 'student',
        'active': true,
      };
      await _user(
        user.uid,
      ).set({...profile, 'createdAt': FieldValue.serverTimestamp()});
      return (profile, null);
    }
    if (data['active'] == false) {
      await auth.signOut();
      return (
        null,
        'This account has been deactivated. Contact your placement office.',
      );
    }
    return ({...data, 'email': email}, null);
  }

  /// The signed-in user's profile document, fresh from the server.
  Future<Map<String, dynamic>?> fetchProfile() async {
    final id = uid;
    if (id == null) return null;
    return (await _user(
      id,
    ).get(const GetOptions(source: Source.server))).data();
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await auth.sendPasswordResetEmail(email: email);
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e);
    }
  }

  Future<void> logOut() => auth.signOut();

  /// Deletes the user's data and account. Firebase asks for a recent log-in
  /// before deleting an account, so this may return that error.
  Future<String?> deleteAccount() async {
    final user = auth.currentUser;
    if (user == null) return 'Log out and log in again first.';
    try {
      final attempts = await _user(user.uid).collection('attempts').get();
      final batch = db.batch();
      for (final d in attempts.docs) {
        batch.delete(d.reference);
      }
      batch
        ..delete(_user(user.uid).collection('private').doc('resume'))
        ..delete(_user(user.uid));
      await batch.commit();
      await user.delete();
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        return 'For safety, log out and log in again, then delete your account.';
      }
      return _authMessage(e);
    } on FirebaseException catch (e) {
      return 'Could not delete the account (${e.code}).';
    }
  }

  static String _authMessage(FirebaseAuthException e) => switch (e.code) {
    'email-already-in-use' =>
      'An account with this email already exists. Log in instead.',
    'invalid-email' => 'That email address is not valid.',
    'weak-password' => 'Choose a stronger password (at least 8 characters).',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' => 'Email or password is incorrect.',
    'user-disabled' => 'This account has been disabled.',
    'too-many-requests' => 'Too many attempts. Wait a minute and try again.',
    'network-request-failed' => 'No internet connection.',
    'operation-not-allowed' =>
      'This sign-in method is not enabled in Firebase yet.',
    'account-exists-with-different-credential' =>
      'This email already has a password account. Log in with email and password.',
    'popup-blocked' => 'Allow pop-ups for this site, then try again.',
    _ => e.message ?? 'Something went wrong (${e.code}).',
  };

  // ─── Signed-in user's data ───────────────────────────────────────────────

  Future<List<QuizAttempt>> loadAttempts() async {
    final id = uid;
    if (id == null) return [];
    final snap = await _user(
      id,
    ).collection('attempts').orderBy('date', descending: true).get();
    return [for (final d in snap.docs) QuizAttempt.fromJson(d.data())];
  }

  Future<ResumeData?> loadResume() async {
    final id = uid;
    if (id == null) return null;
    final data = (await _user(
      id,
    ).collection('private').doc('resume').get()).data();
    return data == null ? null : ResumeData.fromJson(data);
  }

  Future<void> saveProfile(UserProfile p) async {
    final id = uid;
    if (id == null) return;
    await _user(id).set({
      'name': p.name,
      'college': p.college,
      'course': p.course,
      'year': p.year,
      'branch': p.branch,
    }, SetOptions(merge: true));
  }

  /// Saves one attempt plus the score summary staff screens read.
  Future<void> addAttempt(QuizAttempt a, Map<String, dynamic> summary) async {
    final id = uid;
    if (id == null) return;
    final batch = db.batch()
      ..set(_user(id).collection('attempts').doc(), a.toJson())
      ..set(_user(id), summary, SetOptions(merge: true));
    await batch.commit();
  }

  Future<void> saveResume(ResumeData r) async {
    final id = uid;
    if (id == null) return;
    await _user(id).collection('private').doc('resume').set(r.toJson());
  }

  // ─── Staff ───────────────────────────────────────────────────────────────

  Stream<List<CampusUser>> users() => db
      .collection('users')
      .snapshots()
      .map((s) => [for (final d in s.docs) _campusUser(d.id, d.data())]);

  static CampusUser _campusUser(String uid, Map<String, dynamic> j) =>
      CampusUser.fromJson(j, uid: uid);

  /// Sets the role and closes any pending staff request.
  Future<void> setRole(String uid, UserRole role) => _user(
    uid,
  ).update({'role': role.name, 'requestedRole': FieldValue.delete()});

  /// Admin edits (name, course, branch, year, subjects, batches) or, for
  /// faculty, a student's branch and year.
  Future<void> updateUser(String uid, Map<String, dynamic> fields) =>
      _user(uid).update(fields);

  /// Creates an account for someone else (admin or faculty) without signing
  /// the current user out: a second Firebase app signs up the new user, who
  /// then gets a verification email and a "set your password" email.
  Future<String?> createAccount({
    required String name,
    required String email,
    required UserRole role,
    String course = '',
    String branch = '',
    String year = '',
    List<String> subjects = const [],
    List<String> batches = const [],
  }) async {
    FirebaseApp? app;
    try {
      app = await Firebase.initializeApp(
        name: 'create-${DateTime.now().microsecondsSinceEpoch}',
        options: DefaultFirebaseOptions.currentPlatform,
      );
      final auth2 = FirebaseAuth.instanceFor(app: app);
      final db2 = FirebaseFirestore.instanceFor(app: app);
      final cred = await auth2.createUserWithEmailAndPassword(
        email: email,
        password: _randomPassword(),
      );
      final user = cred.user!;
      await db2.collection('users').doc(user.uid).set({
        'name': name,
        'email': email,
        'role': 'student',
        'active': true,
        'course': course,
        'branch': branch,
        'year': year,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await user.updateDisplayName(name);
      await user.sendEmailVerification();
      await auth2.sendPasswordResetEmail(email: email);
      await auth2.signOut();
      if (role != UserRole.student ||
          subjects.isNotEmpty ||
          batches.isNotEmpty) {
        // Staff details are set by the signed-in admin (security rules).
        await _user(
          user.uid,
        ).update({'role': role.name, 'subjects': subjects, 'batches': batches});
      }
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e);
    } on FirebaseException catch (e) {
      return 'Could not create the account (${e.code}).';
    } finally {
      await app?.delete();
    }
  }

  static String _randomPassword() {
    const chars =
        'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#%';
    final r = Random.secure();
    return List.generate(24, (_) => chars[r.nextInt(chars.length)]).join();
  }

  Future<void> declineRequest(String uid) =>
      _user(uid).update({'requestedRole': FieldValue.delete()});
  Future<void> setActive(String uid, bool active) =>
      _user(uid).update({'active': active});

  Stream<List<PlacementDrive>> drives() => db
      .collection('drives')
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs)
            PlacementDrive.fromJson({...d.data(), 'id': d.id}),
        ],
      );
  Future<void> saveDrive(PlacementDrive d) =>
      db.collection('drives').doc(d.id).set(d.toJson());
  Future<void> deleteDrive(String id) =>
      db.collection('drives').doc(id).delete();

  Stream<List<Announcement>> notices() => db
      .collection('notices')
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs)
            Announcement.fromJson({...d.data(), 'id': d.id}),
        ],
      );
  Future<void> saveNotice(Announcement n) =>
      db.collection('notices').doc(n.id).set(n.toJson());
  Future<void> deleteNotice(String id) =>
      db.collection('notices').doc(id).delete();

  /// Question edits: {kind: aptitude|coding|deleted, question: {...}}.
  Stream<List<Map<String, dynamic>>> questionEdits() => db
      .collection('questionEdits')
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs) {...d.data(), 'id': d.id},
        ],
      );
  Future<void> saveAptitude(AptitudeQuestion q) => db
      .collection('questionEdits')
      .doc(q.id)
      .set({'kind': 'aptitude', 'question': q.toJson()});
  Future<void> saveCoding(CodingQuestion q) => db
      .collection('questionEdits')
      .doc(q.id)
      .set({'kind': 'coding', 'question': q.toJson()});
  Future<void> deleteQuestion(String id) =>
      db.collection('questionEdits').doc(id).set({'kind': 'deleted'});
}
