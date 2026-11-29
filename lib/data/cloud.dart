import 'dart:async';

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
///   config/accessCodes          staff sign-up codes (console only)
class Cloud {
  Cloud._(this.auth, this.db);

  final FirebaseAuth auth;
  final FirebaseFirestore db;

  static Cloud? instance;

  static Future<void> init() async {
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

  /// Creates the account and its profile. Returns an error message or null.
  Future<String?> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String accessCode = '',
  }) async {
    try {
      final cred = await auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      try {
        await _user(cred.user!.uid).set({
          'name': name,
          'email': email,
          'role': role.name,
          'active': true,
          if (role != UserRole.student) 'accessCode': accessCode,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } on FirebaseException catch (e) {
        // Security rules reject a staff role without the right code: undo the account.
        await cred.user!.delete();
        if (e.code == 'permission-denied') {
          return 'Wrong access code for ${role.label}.';
        }
        rethrow;
      }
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
      final snap = await _user(cred.user!.uid).get();
      final data = snap.data();
      if (data == null) {
        // Account made outside the app: give it a student profile.
        final profile = {
          'name': email.split('@').first,
          'email': email,
          'role': 'student',
          'active': true,
        };
        await _user(cred.user!.uid).set(profile);
        return (profile, null);
      }
      if (data['active'] == false) {
        await auth.signOut();
        return (
          null,
          'This account has been deactivated. Contact your placement office.',
        );
      }
      return (data, null);
    } on FirebaseAuthException catch (e) {
      return (null, _authMessage(e));
    } on FirebaseException catch (e) {
      return (null, 'Could not sign in (${e.code}).');
    }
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
    'operation-not-allowed' => 'Email sign-in is not enabled in Firebase yet.',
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
      CampusUser(
        uid: uid,
        email: j['email'] as String? ?? '',
        name: j['name'] as String? ?? '',
        role: UserRole.fromName(j['role'] as String?),
        active: j['active'] as bool? ?? true,
        college: j['college'] as String? ?? '',
        branch: j['branch'] as String? ?? '',
        year: j['year'] as String? ?? '',
        aptitude: (j['aptitude'] as num?)?.toInt(),
        coding: (j['coding'] as num?)?.toInt(),
        quizzes: (j['quizzes'] as num?)?.toInt() ?? 0,
        lastActive: j['lastActive'] == null
            ? null
            : DateTime.tryParse(j['lastActive'] as String),
        weakTopics: List<String>.from(j['weakTopics'] as List? ?? const []),
        demo: false,
      );

  Future<void> setRole(String uid, UserRole role) =>
      _user(uid).update({'role': role.name});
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
