import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// How a session in a slot takes place.
class SessionMode {
  static const online = 'online';
  static const inPerson = 'in_person';

  static String label(String mode) => mode == inPerson ? 'In person' : 'Online';
}

/// Whether a slot can still be requested.
class SlotStatus {
  static const open = 'open';
  static const booked = 'booked';
}

/// A time a mentor is available, from the `availability` collection.
class AvailabilitySlot {
  final String id;
  final String mentorId;
  final DateTime start;
  final DateTime end;
  final String mode;
  final String location;
  final String status;

  const AvailabilitySlot({
    required this.id,
    required this.mentorId,
    required this.start,
    required this.end,
    required this.mode,
    required this.location,
    required this.status,
  });

  bool get isOpen => status == SlotStatus.open;
  bool get isBooked => status == SlotStatus.booked;
  Duration get duration => end.difference(start);

  /// True if this slot and [start]–[end] share any time.
  bool overlaps(DateTime otherStart, DateTime otherEnd) =>
      start.isBefore(otherEnd) && otherStart.isBefore(end);

  factory AvailabilitySlot.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return AvailabilitySlot(
      id: doc.id,
      mentorId: d['mentorId'] as String? ?? '',
      start: (d['start'] as Timestamp?)?.toDate() ?? DateTime(2000),
      end: (d['end'] as Timestamp?)?.toDate() ?? DateTime(2000),
      mode: d['mode'] as String? ?? SessionMode.online,
      location: d['location'] as String? ?? '',
      status: d['status'] as String? ?? SlotStatus.open,
    );
  }
}

/// Mentor availability: dated time slots that mentees can request
/// (function 8). Stored in the `availability` collection.
class AvailabilityService {
  static final _db = FirebaseFirestore.instance;
  static final _col = _db.collection('availability');

  /// Furthest ahead a slot can be added.
  static const maxDaysAhead = 90;

  /// A mentor's upcoming slots (not yet ended), soonest first.
  /// Filtered and sorted on the phone so no composite index is needed.
  static Stream<List<AvailabilitySlot>> upcomingFor(String mentorId) {
    return _col.where('mentorId', isEqualTo: mentorId).snapshots().map((snap) {
      final now = DateTime.now();
      final slots =
          snap.docs
              .map(AvailabilitySlot.fromDoc)
              .where((s) => s.end.isAfter(now))
              .toList()
            ..sort((a, b) => a.start.compareTo(b.start));
      return slots;
    });
  }

  /// Adds one slot per entry in [starts], each lasting [duration].
  /// [existing] is the mentor's current slots, used to reject overlaps.
  /// Returns null on success, otherwise a message to show.
  static Future<String?> addSlots({
    required List<DateTime> starts,
    required Duration duration,
    required String mode,
    required String location,
    required List<AvailabilitySlot> existing,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'You are not signed in.';

    final now = DateTime.now();
    final latest = now.add(const Duration(days: maxDaysAhead + 1));

    for (final start in starts) {
      final end = start.add(duration);
      if (!start.isAfter(now)) {
        return 'Slots must start in the future.';
      }
      if (start.isAfter(latest)) {
        return 'Slots can be at most $maxDaysAhead days ahead.';
      }
      final clash = existing.where((s) => s.overlaps(start, end));
      if (clash.isNotEmpty) {
        return 'This overlaps a slot you already have on '
            '${clash.first.start.day}/${clash.first.start.month}.';
      }
    }

    try {
      final batch = _db.batch();
      for (final start in starts) {
        batch.set(_col.doc(), {
          'mentorId': uid,
          'start': Timestamp.fromDate(start),
          'end': Timestamp.fromDate(start.add(duration)),
          'mode': mode,
          'location': location.trim(),
          'status': SlotStatus.open,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      // Setting availability makes you a mentor.
      batch.update(_db.collection('users').doc(uid), {'isMentor': true});
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Permission denied. Your account must be verified, and the '
            'latest firestore.rules must be published.';
      }
      return e.message ?? 'Could not save your availability.';
    }
  }

  /// Deletes an open slot. Booked slots are cancelled through the session.
  static Future<String?> delete(AvailabilitySlot slot) async {
    if (slot.isBooked) {
      return 'This slot is booked. Cancel the session instead.';
    }
    try {
      await _col.doc(slot.id).delete();
      return null;
    } on FirebaseException catch (e) {
      return e.message ?? 'Could not delete the slot.';
    }
  }
}
