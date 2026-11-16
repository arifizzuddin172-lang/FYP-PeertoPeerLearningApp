import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fyp1/AvailabilityService.dart';
import 'package:fyp1/NotificationService.dart';

/// Where a session is in its life.
class SessionStatus {
  static const pending = 'pending'; // requested by mentee, waiting for mentor
  static const accepted = 'accepted'; // mentor accepted (function 9)
  static const rejected = 'rejected'; // mentor declined (function 9)
  static const cancelled = 'cancelled'; // withdrawn (function 10)

  static String label(String s) => switch (s) {
    pending => 'Pending',
    accepted => 'Accepted',
    rejected => 'Declined',
    cancelled => 'Cancelled',
    _ => s,
  };
}

/// A session request / booked session from the `sessions` collection.
///
/// The document id is `{slotId}_{menteeId}`, so a mentee can only request
/// a given slot once (the database refuses a second create).
class Session {
  final String id;
  final String mentorId;
  final String menteeId;
  final String mentorName;
  final String menteeName;
  final String slotId;
  final String skillId;
  final String skillTitle;
  final DateTime start;
  final DateTime end;
  final String mode;
  final String location;
  final String note;

  /// Mentor's reason when declining (optional).
  final String? responseNote;

  /// Who cancelled (uid) and why, when status is cancelled.
  final String? cancelledBy;
  final String? cancelReason;

  /// Set when the mentee has rated this session (function 11).
  final bool reviewed;
  final int? rating;
  final String status;
  final DateTime? createdAt;

  const Session({
    required this.id,
    required this.mentorId,
    required this.menteeId,
    required this.mentorName,
    required this.menteeName,
    required this.slotId,
    required this.skillId,
    required this.skillTitle,
    required this.start,
    required this.end,
    required this.mode,
    required this.location,
    required this.note,
    this.responseNote,
    this.cancelledBy,
    this.cancelReason,
    this.reviewed = false,
    this.rating,
    required this.status,
    this.createdAt,
  });

  bool get isPending => status == SessionStatus.pending;
  bool get isAccepted => status == SessionStatus.accepted;

  /// Still holds the slot (not declined or withdrawn).
  bool get isActive => isPending || isAccepted;
  bool get isRejected => status == SessionStatus.rejected;
  bool get isCancelled => status == SessionStatus.cancelled;

  /// Accepted and already finished.
  bool get isCompleted => isAccepted && !end.isAfter(DateTime.now());

  /// Finished and not yet rated by the mentee.
  bool get canBeReviewed => isCompleted && !reviewed;

  /// Accepted and not yet finished.
  bool get isUpcoming => isAccepted && end.isAfter(DateTime.now());

  /// Accepted and happening right now.
  bool get isLive {
    final now = DateTime.now();
    return isAccepted && !start.isAfter(now) && end.isAfter(now);
  }

  factory Session.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return Session(
      id: doc.id,
      mentorId: d['mentorId'] as String? ?? '',
      menteeId: d['menteeId'] as String? ?? '',
      mentorName: d['mentorName'] as String? ?? '',
      menteeName: d['menteeName'] as String? ?? '',
      slotId: d['slotId'] as String? ?? '',
      skillId: d['skillId'] as String? ?? '',
      skillTitle: d['skillTitle'] as String? ?? '',
      start: (d['start'] as Timestamp?)?.toDate() ?? DateTime(2000),
      end: (d['end'] as Timestamp?)?.toDate() ?? DateTime(2000),
      mode: d['mode'] as String? ?? SessionMode.online,
      location: d['location'] as String? ?? '',
      note: d['note'] as String? ?? '',
      responseNote: d['responseNote'] as String?,
      cancelledBy: d['cancelledBy'] as String?,
      cancelReason: d['cancelReason'] as String?,
      reviewed: d['reviewed'] as bool? ?? false,
      rating: (d['rating'] as num?)?.toInt(),
      status: d['status'] as String? ?? SessionStatus.pending,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class SessionService {
  static final _db = FirebaseFirestore.instance;
  static final _col = _db.collection('sessions');

  static String requestId(String slotId, String menteeId) =>
      '${slotId}_$menteeId';

  /// Every session where the signed-in user is the mentee, newest first.
  static Stream<List<Session>> asMentee(String uid) {
    return _col.where('menteeId', isEqualTo: uid).snapshots().map((snap) {
      final list = snap.docs.map(Session.fromDoc).toList()
        ..sort((a, b) => b.start.compareTo(a.start));
      return list;
    });
  }

  /// Every session where the signed-in user is the mentor, soonest first.
  static Stream<List<Session>> asMentor(String uid) {
    return _col.where('mentorId', isEqualTo: uid).snapshots().map((snap) {
      final list = snap.docs.map(Session.fromDoc).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      return list;
    });
  }

  /// Mentor accepts [session]. In one transaction:
  /// - the session becomes accepted and its slot booked,
  /// - [competing] pending requests for the same slot are declined,
  /// - the mentee (and each declined mentee) is notified.
  /// Returns null on success, otherwise a message to show.
  static Future<String?> accept(
    Session session, {
    required List<Session> competing,
    required String whenLabel,
  }) async {
    if (!session.start.isAfter(DateTime.now())) {
      return 'This session time has already passed.';
    }
    final sessionRef = _col.doc(session.id);
    final slotRef = _db.collection('availability').doc(session.slotId);

    try {
      await _db.runTransaction((tx) async {
        final current = await tx.get(sessionRef);
        final slot = await tx.get(slotRef);
        if (current.data()?['status'] != SessionStatus.pending) {
          throw const _Refused('This request has already been answered.');
        }
        if (!slot.exists || slot.data()?['status'] != SlotStatus.open) {
          throw const _Refused('This time is no longer available.');
        }

        tx.update(sessionRef, {
          'status': SessionStatus.accepted,
          'respondedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        tx.update(slotRef, {
          'status': SlotStatus.booked,
          'bookedSessionId': session.id,
        });
        NotificationService.addToTransaction(
          tx,
          userId: session.menteeId,
          type: NotificationType.sessionAccepted,
          title: '${session.mentorName} accepted your request',
          body: '${session.skillTitle} • $whenLabel',
          refId: session.id,
        );

        for (final other in competing) {
          if (other.id == session.id) continue;
          tx.update(_col.doc(other.id), {
            'status': SessionStatus.rejected,
            'responseNote': 'This time was booked by another student.',
            'respondedAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          NotificationService.addToTransaction(
            tx,
            userId: other.menteeId,
            type: NotificationType.sessionDeclined,
            title: 'That time is no longer available',
            body:
                '${other.mentorName} booked $whenLabel with another '
                'student. Try another time.',
            refId: other.id,
          );
        }
      });
      return null;
    } on _Refused catch (e) {
      return e.message;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Permission denied. Check the latest firestore.rules are '
            'published.';
      }
      return e.message ?? 'Could not accept the request.';
    }
  }

  /// Cancels [session] and notifies the other person, in one batch.
  /// - A mentee can withdraw a pending request or cancel an accepted session.
  /// - A mentor can cancel an accepted session.
  /// If it was accepted, the slot is opened again for other students.
  static Future<String?> cancel(
    Session session, {
    String? reason,
    required String whenLabel,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'You are not signed in.';
    if (!session.start.isAfter(DateTime.now())) {
      return 'This session has already started.';
    }
    final byMentor = uid == session.mentorId;
    if (byMentor && !session.isAccepted) {
      return 'Answer pending requests from the Requests view instead.';
    }
    if (!session.isActive) return 'This session is no longer active.';

    final trimmed = reason?.trim() ?? '';
    final withdrawing = session.isPending; // mentee withdrawing a request

    try {
      final batch = _db.batch();
      batch.update(_col.doc(session.id), {
        'status': SessionStatus.cancelled,
        'cancelledBy': uid,
        'cancelReason': trimmed.isEmpty ? null : trimmed,
        'cancelledAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (session.isAccepted) {
        batch.update(_db.collection('availability').doc(session.slotId), {
          'status': SlotStatus.open,
          'bookedSessionId': FieldValue.delete(),
        });
      }

      final otherId = byMentor ? session.menteeId : session.mentorId;
      final myName = byMentor ? session.mentorName : session.menteeName;
      NotificationService.addTo(
        batch,
        userId: otherId,
        type: NotificationType.sessionCancelled,
        title: withdrawing
            ? '$myName withdrew their request'
            : '$myName cancelled your session',
        body: trimmed.isEmpty
            ? '${session.skillTitle} • $whenLabel'
            : '${session.skillTitle} • $whenLabel\n"$trimmed"',
        refId: session.id,
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Permission denied. The session may have changed, or the '
            'latest firestore.rules are not published.';
      }
      return e.message ?? 'Could not cancel the session.';
    }
  }

  /// Mentor declines [session], with an optional [reason] for the mentee.
  /// The slot stays open for others.
  static Future<String?> decline(
    Session session, {
    String? reason,
    required String whenLabel,
  }) async {
    final trimmed = reason?.trim() ?? '';
    try {
      final batch = _db.batch();
      batch.update(_col.doc(session.id), {
        'status': SessionStatus.rejected,
        'responseNote': trimmed.isEmpty ? null : trimmed,
        'respondedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      NotificationService.addTo(
        batch,
        userId: session.menteeId,
        type: NotificationType.sessionDeclined,
        title: '${session.mentorName} declined your request',
        body: trimmed.isEmpty
            ? '${session.skillTitle} • $whenLabel'
            : '${session.skillTitle} • $whenLabel\n"$trimmed"',
        refId: session.id,
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'This request may have already been answered.';
      }
      return e.message ?? 'Could not decline the request.';
    }
  }

  /// Sends a request for [slot] to its mentor and notifies them, in one
  /// batch. [whenLabel] is the slot time already formatted for display.
  /// Returns null on success, otherwise a message to show.
  static Future<String?> request({
    required AvailabilitySlot slot,
    required String mentorName,
    required String menteeName,
    required String skillId,
    required String skillTitle,
    required String note,
    required String whenLabel,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'You are not signed in.';
    if (slot.mentorId == uid) return "You can't request your own slot.";
    if (!slot.isOpen) return 'This slot has just been booked by someone else.';
    if (!slot.start.isAfter(DateTime.now())) {
      return 'This slot has already started.';
    }

    final ref = _col.doc(requestId(slot.id, uid));
    try {
      final batch = _db.batch();
      batch.set(ref, {
        'mentorId': slot.mentorId,
        'menteeId': uid,
        'mentorName': mentorName,
        'menteeName': menteeName,
        'slotId': slot.id,
        'skillId': skillId,
        'skillTitle': skillTitle,
        'start': Timestamp.fromDate(slot.start),
        'end': Timestamp.fromDate(slot.end),
        'mode': slot.mode,
        'location': slot.location,
        'note': note.trim(),
        'status': SessionStatus.pending,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      NotificationService.addTo(
        batch,
        userId: slot.mentorId,
        type: NotificationType.sessionRequested,
        title: '$menteeName requested a session',
        body: '$skillTitle • $whenLabel',
        refId: ref.id,
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        // Most likely: already requested, slot no longer open, account not
        // verified, or rules not published.
        return "Couldn't send the request. You may have already requested "
            'this slot, or it is no longer open.';
      }
      return e.message ?? 'Could not send the request.';
    }
  }
}

/// Thrown inside a transaction to abort it with a message for the user.
class _Refused implements Exception {
  final String message;
  const _Refused(this.message);
}
