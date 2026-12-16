import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// A student's email and student ID. They live in
/// `users/{uid}/private/contact`, which only the student and admins can
/// read, instead of on the public `users/{uid}` profile.
class PrivateInfo {
  final String email;
  final String studentId;

  const PrivateInfo({required this.email, required this.studentId});

  static const empty = PrivateInfo(email: '', studentId: '');

  factory PrivateInfo.fromMap(Map<String, dynamic>? d) => PrivateInfo(
    email: d?['email'] as String? ?? '',
    studentId: d?['studentId'] as String? ?? '',
  );

  Map<String, dynamic> toMap() => {'email': email, 'studentId': studentId};
}

class PrivateInfoService {
  static final _db = FirebaseFirestore.instance;

  static DocumentReference<Map<String, dynamic>> _user(String uid) =>
      _db.collection('users').doc(uid);

  static DocumentReference<Map<String, dynamic>> ref(String uid) =>
      _user(uid).collection('private').doc('contact');

  /// Reads a student's private details. Allowed for the student and admins.
  /// Accounts not yet moved fall back to the values on the public profile.
  static Future<PrivateInfo> get(
    String uid, {
    Map<String, dynamic>? legacy,
  }) async {
    final doc = await ref(uid).get();
    if (doc.exists) return PrivateInfo.fromMap(doc.data());
    return PrivateInfo.fromMap(legacy);
  }

  /// Whether a `users/{uid}` document still holds the old public fields.
  static bool hasLegacyFields(Map<String, dynamic>? data) =>
      data != null &&
      (data.containsKey('email') || data.containsKey('studentId'));

  /// uids already moved (or being moved) in this app session.
  static final _moved = <String>{};

  /// Moves email and student ID off the public profile into the private
  /// document, in one atomic write. Run by the student themselves on sign-in,
  /// or by an admin for accounts that haven't signed in since.
  /// Safe to call repeatedly; failures are ignored and retried next time.
  static Future<void> moveToPrivate(
    String uid,
    Map<String, dynamic> data,
  ) async {
    if (!hasLegacyFields(data) || !_moved.add(uid)) return;
    try {
      final me = FirebaseAuth.instance.currentUser;
      final isSelf = me?.uid == uid;
      final private = await ref(uid).get();

      final batch = _db.batch();
      if (!private.exists) {
        batch.set(
          ref(uid),
          PrivateInfo(
            // The student's own copy uses their login email (the rules check
            // it); an admin copies exactly what is on the profile.
            email: isSelf
                ? (me!.email ?? data['email'] as String? ?? '')
                : data['email'] as String? ?? '',
            studentId: data['studentId'] as String? ?? '',
          ).toMap(),
        );
      }
      batch.update(_user(uid), {
        'email': FieldValue.delete(),
        'studentId': FieldValue.delete(),
      });
      await batch.commit();
    } catch (_) {
      // Most likely the new rules aren't published yet. Try again later.
      _moved.remove(uid);
    }
  }
}
