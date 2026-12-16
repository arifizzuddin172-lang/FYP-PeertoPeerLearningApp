import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fyp1/NotificationService.dart';
import 'package:fyp1/UserProfile.dart';

/// Admin-only actions. Firestore security rules (firestore.rules) are what
/// actually enforce that only admins can do these.
class AdminService {
  static final _db = FirebaseFirestore.instance;

  /// All users, newest first. Filtered by status on the phone, which is
  /// fine at university scale and needs no composite index.
  static Stream<List<UserProfile>> usersStream() {
    return _db.collection('users').snapshots().map((snap) {
      final users = snap.docs.map(UserProfile.fromDoc).toList();
      users.sort(
        (a, b) => (b.createdAt ?? DateTime(2000)).compareTo(
          a.createdAt ?? DateTime(2000),
        ),
      );
      return users;
    });
  }

  static Future<String?> verify(UserProfile user) => _setStatus(
    user,
    AccountStatus.verified,
    type: user.isSuspended
        ? NotificationType.accountReinstated
        : NotificationType.accountVerified,
    title: user.isSuspended
        ? 'Your account has been reinstated'
        : 'Your account is verified',
    body:
        'You can now post skills, request sessions and take part in '
        'the learning hub.',
  );

  static Future<String?> suspend(UserProfile user, String reason) => _setStatus(
    user,
    AccountStatus.suspended,
    reason: reason,
    type: NotificationType.accountSuspended,
    title: 'Your account has been suspended',
    body: 'Reason: $reason',
  );

  /// Updates the user's status and notifies them, in one batch.
  /// Returns null on success, otherwise an error message.
  static Future<String?> _setStatus(
    UserProfile user,
    String status, {
    String? reason,
    required String type,
    required String title,
    required String body,
  }) async {
    final adminUid = FirebaseAuth.instance.currentUser?.uid;
    if (adminUid == null) return 'You are not signed in.';
    if (user.uid == adminUid) return "You can't change your own account.";
    if (user.isAdmin) return "Admin accounts can't be changed here.";

    try {
      final batch = _db.batch();
      batch.update(_db.collection('users').doc(user.uid), {
        'status': status,
        'statusReason': reason,
        'statusUpdatedAt': FieldValue.serverTimestamp(),
        'statusUpdatedBy': adminUid,
      });
      NotificationService.addTo(
        batch,
        userId: user.uid,
        type: type,
        title: title,
        body: body,
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Permission denied. Check that your account has role "admin" '
            'and the latest firestore.rules are deployed.';
      }
      return e.message ?? 'Could not update the account.';
    }
  }
}
