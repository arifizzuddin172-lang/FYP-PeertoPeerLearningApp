import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Kinds of notification. Later functions add their own (sessions, forum...).
class NotificationType {
  static const accountVerified = 'account_verified';
  static const accountSuspended = 'account_suspended';
  static const accountReinstated = 'account_reinstated';
  static const sessionRequested = 'session_requested';
  static const sessionAccepted = 'session_accepted';
  static const sessionDeclined = 'session_declined';
  static const sessionCancelled = 'session_cancelled';
  static const sessionReviewed = 'session_reviewed';
  static const forumReply = 'forum_reply';
  static const groupJoined = 'group_joined';
  static const groupJoinRequest = 'group_join_request';
  static const groupJoinApproved = 'group_join_approved';
  static const groupJoinDeclined = 'group_join_declined';
  static const groupClosed = 'group_closed';
  static const groupReopened = 'group_reopened';
  static const groupRemoved = 'group_removed';
  static const contentRemoved = 'content_removed';
  static const contentRestored = 'content_restored';

  /// Shown from the `announcements` collection, not stored per user.
  static const announcement = 'announcement';

  /// Types that open a study group when tapped.
  static bool isGroup(String type) => type.startsWith('group_');

  /// Types that open the Sessions tab when tapped.
  static bool isSession(String type) => type.startsWith('session_');
}

class AppNotification {
  final String id;
  final String type;
  final String title;
  final String body;
  final String? refId;
  final bool read;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.refId,
    required this.read,
    this.createdAt,
  });

  factory AppNotification.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data();
    return AppNotification(
      id: doc.id,
      type: d['type'] as String? ?? '',
      title: d['title'] as String? ?? '',
      body: d['body'] as String? ?? '',
      refId: d['refId'] as String?,
      read: d['read'] as bool? ?? false,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// In-app notifications stored in the `notifications` collection.
///
/// These appear while the app is open (bell + list). Push notifications when
/// the app is closed would need Cloud Functions (Blaze plan).
class NotificationService {
  static final _col = FirebaseFirestore.instance.collection('notifications');

  /// Creates a notification for [userId], sent by the signed-in user.
  /// Can be added to a [batch] so it is written together with the action
  /// that caused it.
  static void addTo(
    WriteBatch batch, {
    required String userId,
    required String type,
    required String title,
    required String body,
    String? refId,
  }) {
    batch.set(_col.doc(), _data(userId, type, title, body, refId));
  }

  /// Same as [addTo], inside a transaction.
  static void addToTransaction(
    Transaction tx, {
    required String userId,
    required String type,
    required String title,
    required String body,
    String? refId,
  }) {
    tx.set(_col.doc(), _data(userId, type, title, body, refId));
  }

  static Map<String, dynamic> _data(
    String userId,
    String type,
    String title,
    String body,
    String? refId,
  ) => {
    'userId': userId,
    'fromUserId': FirebaseAuth.instance.currentUser?.uid,
    'type': type,
    'title': title,
    'body': body,
    'refId': refId,
    'read': false,
    'createdAt': FieldValue.serverTimestamp(),
  };

  /// Newest first. Sorted on the phone so no composite index is needed.
  static Stream<List<AppNotification>> stream(String userId) {
    return _col.where('userId', isEqualTo: userId).snapshots().map((snap) {
      final list = snap.docs.map(AppNotification.fromDoc).toList();
      list.sort(
        (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
          a.createdAt ?? DateTime.now(),
        ),
      );
      return list;
    });
  }

  static Future<void> markRead(String id) =>
      _col.doc(id).update({'read': true});

  static Future<void> markAllRead(List<AppNotification> items) async {
    final unread = items.where((n) => !n.read).toList();
    if (unread.isEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final n in unread) {
      batch.update(_col.doc(n.id), {'read': true});
    }
    await batch.commit();
  }

  static Future<void> delete(String id) => _col.doc(id).delete();
}
