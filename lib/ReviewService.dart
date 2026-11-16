import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fyp1/NotificationService.dart';
import 'package:fyp1/SessionService.dart';

/// A mentee's rating of a finished session, from `reviews/{sessionId}`.
/// Using the session id as the document id means one review per session.
class Review {
  final String id;
  final String mentorId;
  final String menteeId;
  final String menteeName;
  final String skillId;
  final String skillTitle;
  final int rating;
  final String comment;
  final DateTime? createdAt;

  const Review({
    required this.id,
    required this.mentorId,
    required this.menteeId,
    required this.menteeName,
    required this.skillId,
    required this.skillTitle,
    required this.rating,
    required this.comment,
    this.createdAt,
  });

  factory Review.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Review(
      id: doc.id,
      mentorId: d['mentorId'] as String? ?? '',
      menteeId: d['menteeId'] as String? ?? '',
      menteeName: d['menteeName'] as String? ?? '',
      skillId: d['skillId'] as String? ?? '',
      skillTitle: d['skillTitle'] as String? ?? '',
      rating: (d['rating'] as num?)?.toInt() ?? 0,
      comment: d['comment'] as String? ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class ReviewService {
  static final _db = FirebaseFirestore.instance;
  static final _col = _db.collection('reviews');

  /// Reviews of one skill post, newest first (sorted on the phone, so no
  /// composite index is needed).
  static Stream<List<Review>> forSkill(String skillId) {
    return _col.where('skillId', isEqualTo: skillId).snapshots().map((snap) {
      final list = snap.docs.map(Review.fromDoc).toList()
        ..sort(
          (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
            a.createdAt ?? DateTime.now(),
          ),
        );
      return list;
    });
  }

  /// Every review a mentor has received, newest first (shown on profiles).
  static Stream<List<Review>> forMentor(String mentorId) {
    return _col.where('mentorId', isEqualTo: mentorId).snapshots().map((snap) {
      final list = snap.docs.map(Review.fromDoc).toList()
        ..sort(
          (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
            a.createdAt ?? DateTime.now(),
          ),
        );
      return list;
    });
  }

  /// Mentee rates a finished [session] (1–5 stars, optional comment).
  /// In one transaction:
  /// - creates the review,
  /// - marks the session as reviewed,
  /// - adds the rating to the mentor's overall rating and session count,
  /// - adds it to the skill post's rating (if the post still exists),
  /// - notifies the mentor.
  /// The security rules check every number, so ratings can't be faked.
  /// Returns null on success, otherwise a message to show.
  static Future<String?> submit(
    Session session, {
    required int rating,
    required String comment,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'You are not signed in.';
    if (uid != session.menteeId) return 'Only the mentee can rate a session.';
    if (!session.isCompleted) return 'You can rate a session after it ends.';
    if (rating < 1 || rating > 5) return 'Choose 1 to 5 stars.';

    final reviewRef = _col.doc(session.id);
    final sessionRef = _db.collection('sessions').doc(session.id);
    final mentorRef = _db.collection('users').doc(session.mentorId);
    final skillRef = session.skillId.isEmpty
        ? null
        : _db.collection('skills').doc(session.skillId);
    final text = comment.trim();

    try {
      await _db.runTransaction((tx) async {
        // All reads first (a Firestore transaction rule).
        final current = await tx.get(sessionRef);
        final skill = skillRef == null ? null : await tx.get(skillRef);

        final data = current.data() ?? const {};
        if (data['reviewed'] == true) {
          throw const _Refused('You have already rated this session.');
        }
        if (data['status'] != SessionStatus.accepted) {
          throw const _Refused('Only completed sessions can be rated.');
        }

        tx.set(reviewRef, {
          'sessionId': session.id,
          'mentorId': session.mentorId,
          'menteeId': uid,
          'menteeName': session.menteeName,
          'skillId': session.skillId,
          'skillTitle': session.skillTitle,
          'rating': rating,
          'comment': text,
          'createdAt': FieldValue.serverTimestamp(),
        });

        tx.update(sessionRef, {
          'reviewed': true,
          'rating': rating,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Mentor's overall rating and completed-session count.
        tx.update(mentorRef, {
          'ratingSum': FieldValue.increment(rating),
          'ratingCount': FieldValue.increment(1),
          'sessions': FieldValue.increment(1),
          'lastReviewId': session.id,
        });

        // The skill post's rating, shown on Explore and Skill details.
        if (skill != null && skill.exists && skillRef != null) {
          final s = skill.data() ?? const {};
          final sum = ((s['ratingSum'] as num?) ?? 0) + rating;
          final count = ((s['ratingCount'] as num?)?.toInt() ?? 0) + 1;
          tx.update(skillRef, {
            'ratingSum': sum,
            'ratingCount': count,
            'rating': (sum / count).round(),
            'sessions': ((s['sessions'] as num?)?.toInt() ?? 0) + 1,
            'lastReviewId': session.id,
          });
        }

        NotificationService.addToTransaction(
          tx,
          userId: session.mentorId,
          type: NotificationType.sessionReviewed,
          title:
              '${session.menteeName} rated your session '
              '${'★' * rating}${'☆' * (5 - rating)}',
          body: text.isEmpty
              ? session.skillTitle
              : '${session.skillTitle}\n"$text"',
          refId: session.id,
        );
      });
      return null;
    } on _Refused catch (e) {
      return e.message;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Permission denied. You may have already rated this session, '
            'or the latest firestore.rules are not published.';
      }
      return e.message ?? 'Could not save your rating.';
    }
  }
}

class _Refused implements Exception {
  final String message;
  const _Refused(this.message);
}
