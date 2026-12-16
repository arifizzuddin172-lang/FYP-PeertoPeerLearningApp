import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// A message from an admin to every user, from the `announcements`
/// collection. It is stored once and shown in everyone's notifications
/// (writing one notification per user would need server code).
class Announcement {
  final String id;
  final String title;
  final String body;
  final String authorId;
  final String authorName;
  final DateTime? createdAt;

  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.authorId,
    required this.authorName,
    this.createdAt,
  });

  factory Announcement.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data();
    return Announcement(
      id: doc.id,
      title: d['title'] as String? ?? '',
      body: d['body'] as String? ?? '',
      authorId: d['authorId'] as String? ?? '',
      authorName: d['authorName'] as String? ?? 'Admin',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Unread for a user who last opened their notifications at [seenAt]
  /// (or joined at [joinedAt] if they never have).
  bool isUnreadFor({
    required String uid,
    DateTime? seenAt,
    DateTime? joinedAt,
  }) {
    if (authorId == uid) return false;
    final since = seenAt ?? joinedAt;
    final at = createdAt;
    if (at == null) return false;
    return since == null || at.isAfter(since);
  }
}

class AnnouncementService {
  static final _db = FirebaseFirestore.instance;
  static final _col = _db.collection('announcements');

  static const minTitle = 3;
  static const maxTitle = 100;
  static const maxBody = 1000;

  /// The latest announcements, newest first.
  static Stream<List<Announcement>> stream() => _col
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(Announcement.fromDoc).toList());

  static String? validate(String title, String body) {
    final t = title.trim();
    if (t.length < minTitle)
      return 'Give it a title (at least $minTitle characters).';
    if (t.length > maxTitle)
      return 'Keep the title under $maxTitle characters.';
    if (body.trim().isEmpty) return 'Write the announcement.';
    if (body.trim().length > maxBody)
      return 'Keep it under $maxBody characters.';
    return null;
  }

  /// Admins only (the rules check). Returns an error message or null.
  static Future<String?> post({
    required String title,
    required String body,
    required String authorName,
  }) async {
    final problem = validate(title, body);
    if (problem != null) return problem;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'You are not signed in.';
    try {
      await _col.add({
        'title': title.trim(),
        'body': body.trim(),
        'authorId': uid,
        'authorName': authorName,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return null;
    } on FirebaseException catch (e) {
      return e.code == 'permission-denied'
          ? 'Permission denied. Only admins can post announcements, and the '
                'latest firestore.rules must be published.'
          : e.message ?? 'Could not post the announcement.';
    }
  }

  static Future<String?> delete(String id) async {
    try {
      await _col.doc(id).delete();
      return null;
    } on FirebaseException catch (e) {
      return e.message ?? 'Could not delete the announcement.';
    }
  }

  /// Marks every announcement so far as read for [uid].
  static Future<void> markSeen(String uid) => _db
      .collection('users')
      .doc(uid)
      .update({'announcementsSeenAt': FieldValue.serverTimestamp()})
      .catchError((_) {});
}
