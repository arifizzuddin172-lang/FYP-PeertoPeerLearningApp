import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fyp1/NotificationService.dart';

/// A discussion thread, from the `threads` collection.
class ForumThread {
  final String id;
  final String authorId;
  final String authorName;
  final String title;
  final String body;
  final String subject;
  final int replyCount;

  /// The author and everyone who has replied. They are notified of new
  /// replies.
  final List<String> participantIds;

  /// Set for threads that belong to a study group (function 15).
  final String? groupId;
  final String status;
  final DateTime? createdAt;
  final DateTime? lastReplyAt;

  const ForumThread({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.title,
    required this.body,
    required this.subject,
    required this.replyCount,
    required this.participantIds,
    this.groupId,
    required this.status,
    this.createdAt,
    this.lastReplyAt,
  });

  /// Latest activity: the last reply, or when it was posted.
  DateTime get lastActivity => lastReplyAt ?? createdAt ?? DateTime.now();

  factory ForumThread.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return ForumThread(
      id: doc.id,
      authorId: d['authorId'] as String? ?? '',
      authorName: d['authorName'] as String? ?? '',
      title: d['title'] as String? ?? '',
      body: d['body'] as String? ?? '',
      subject: d['subject'] as String? ?? '',
      replyCount: (d['replyCount'] as num?)?.toInt() ?? 0,
      participantIds: List<String>.from(d['participantIds'] ?? const []),
      groupId: d['groupId'] as String?,
      status: d['status'] as String? ?? 'visible',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      lastReplyAt: (d['lastReplyAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// A reply, from `threads/{threadId}/replies`.
class ForumReply {
  final String id;
  final String authorId;
  final String authorName;
  final String body;
  final DateTime? createdAt;

  const ForumReply({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.body,
    this.createdAt,
  });

  factory ForumReply.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return ForumReply(
      id: doc.id,
      authorId: d['authorId'] as String? ?? '',
      authorName: d['authorName'] as String? ?? '',
      body: d['body'] as String? ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class ForumService {
  static final _db = FirebaseFirestore.instance;
  static final _col = _db.collection('threads');

  static const maxTitle = 120;
  static const maxBody = 5000;
  static const maxReply = 2000;

  /// At most this many people are notified per reply.
  static const _maxNotified = 20;

  /// Public threads (not in a study group), most recently active first.
  /// Sorted on the phone, so no composite index is needed.
  static Stream<List<ForumThread>> threads() {
    return _col.where('status', isEqualTo: 'visible').snapshots().map((snap) {
      final list =
          snap.docs
              .map(ForumThread.fromDoc)
              .where((t) => t.groupId == null)
              .toList()
            ..sort((a, b) => b.lastActivity.compareTo(a.lastActivity));
      return list;
    });
  }

  /// One thread, live (null once deleted).
  static Stream<ForumThread?> watch(String id) => _col
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? ForumThread.fromDoc(d) : null);

  /// Replies, oldest first.
  static Stream<List<ForumReply>> replies(String threadId) {
    return _col
        .doc(threadId)
        .collection('replies')
        .where('status', isEqualTo: 'visible')
        .snapshots()
        .map((snap) {
          final list = snap.docs.map(ForumReply.fromDoc).toList()
            ..sort(
              (a, b) => (a.createdAt ?? DateTime.now()).compareTo(
                b.createdAt ?? DateTime.now(),
              ),
            );
          return list;
        });
  }

  static String _denied(FirebaseException e, String fallback) =>
      e.code == 'permission-denied'
      ? 'Permission denied. Your account must be verified, and the latest '
            'firestore.rules must be published.'
      : e.message ?? fallback;

  /// Starts a thread. Returns null on success, otherwise a message.
  static Future<String?> createThread({
    required String authorName,
    required String title,
    required String body,
    required String subject,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'You are not signed in.';
    if (title.trim().length < 5) {
      return 'Write a title (at least 5 characters).';
    }
    if (body.trim().isEmpty) return 'Describe your question or topic.';

    try {
      await _col.add({
        'authorId': uid,
        'authorName': authorName,
        'title': title.trim(),
        'body': body.trim(),
        'subject': subject,
        'replyCount': 0,
        'participantIds': [uid],
        'groupId': null,
        'status': 'visible',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return null;
    } on FirebaseException catch (e) {
      return _denied(e, 'Could not post the thread.');
    }
  }

  /// Adds a reply and, in the same batch, updates the thread's reply count
  /// and notifies the author and earlier repliers.
  static Future<String?> reply({
    required ForumThread thread,
    required String authorName,
    required String body,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'You are not signed in.';
    final text = body.trim();
    if (text.isEmpty) return 'Write a reply first.';

    final threadRef = _col.doc(thread.id);
    final replyRef = threadRef.collection('replies').doc();

    try {
      final batch = _db.batch();
      batch.set(replyRef, {
        'authorId': uid,
        'authorName': authorName,
        'body': text,
        'status': 'visible',
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.update(threadRef, {
        'replyCount': FieldValue.increment(1),
        'lastReplyAt': FieldValue.serverTimestamp(),
        'lastReplyId': replyRef.id,
        'participantIds': FieldValue.arrayUnion([uid]),
      });

      final preview = text.length > 120 ? '${text.substring(0, 120)}…' : text;
      final toNotify = thread.participantIds
          .where((id) => id != uid)
          .take(_maxNotified);
      for (final userId in toNotify) {
        NotificationService.addTo(
          batch,
          userId: userId,
          type: NotificationType.forumReply,
          title: userId == thread.authorId
              ? '$authorName replied to your thread'
              : '$authorName also replied in a thread',
          body: '${thread.title}\n"$preview"',
          refId: thread.id,
        );
      }
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      return _denied(e, 'Could not post your reply.');
    }
  }

  /// Deletes a thread (its author only; admins moderate in function 17).
  static Future<String?> deleteThread(ForumThread thread) async {
    try {
      await _col.doc(thread.id).delete();
      return null;
    } on FirebaseException catch (e) {
      return e.message ?? 'Could not delete the thread.';
    }
  }
}
