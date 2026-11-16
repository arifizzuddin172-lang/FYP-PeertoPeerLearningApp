import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// One step towards a goal.
class Milestone {
  final String id;
  final String title;
  final bool done;
  final DateTime? doneAt;

  const Milestone({
    required this.id,
    required this.title,
    this.done = false,
    this.doneAt,
  });

  Milestone copyWith({String? title, bool? done, DateTime? doneAt}) =>
      Milestone(
        id: id,
        title: title ?? this.title,
        done: done ?? this.done,
        doneAt: (done ?? this.done) ? (doneAt ?? this.doneAt) : null,
      );

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'done': done,
    'doneAt': doneAt == null ? null : Timestamp.fromDate(doneAt!),
  };

  factory Milestone.fromMap(Map<String, dynamic> m) => Milestone(
    id: m['id'] as String? ?? '',
    title: m['title'] as String? ?? '',
    done: m['done'] as bool? ?? false,
    doneAt: (m['doneAt'] as Timestamp?)?.toDate(),
  );
}

/// A personal learning goal, from `users/{uid}/goals/{goalId}`.
/// Only its owner can see it.
class LearningGoal {
  final String id;
  final String title;
  final String description;
  final String subject;
  final DateTime? targetDate;
  final List<Milestone> milestones;
  final DateTime? createdAt;
  final DateTime? completedAt;

  const LearningGoal({
    required this.id,
    required this.title,
    required this.description,
    required this.subject,
    this.targetDate,
    required this.milestones,
    this.createdAt,
    this.completedAt,
  });

  int get doneCount => milestones.where((m) => m.done).length;

  /// 0.0 – 1.0.
  double get progress => milestones.isEmpty ? 0 : doneCount / milestones.length;
  bool get isComplete =>
      milestones.isNotEmpty && doneCount == milestones.length;

  /// Days until the target date (negative = overdue). Null if no date.
  int? get daysLeft {
    if (targetDate == null) return null;
    final today = DateTime.now();
    final t = DateTime(targetDate!.year, targetDate!.month, targetDate!.day);
    return t.difference(DateTime(today.year, today.month, today.day)).inDays;
  }

  bool get isOverdue => !isComplete && (daysLeft ?? 0) < 0;

  factory LearningGoal.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return LearningGoal(
      id: doc.id,
      title: d['title'] as String? ?? '',
      description: d['description'] as String? ?? '',
      subject: d['subject'] as String? ?? '',
      targetDate: (d['targetDate'] as Timestamp?)?.toDate(),
      milestones: [
        for (final m in (d['milestones'] as List? ?? const []))
          Milestone.fromMap(Map<String, dynamic>.from(m as Map)),
      ],
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      completedAt: (d['completedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class GoalService {
  static const maxTitle = 100;
  static const maxDescription = 500;
  static const maxMilestones = 20;
  static const maxMilestoneTitle = 120;

  static CollectionReference<Map<String, dynamic>> _col(String uid) =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('goals');

  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  static String _error(FirebaseException e, String fallback) =>
      e.code == 'permission-denied'
      ? 'Permission denied. Check the latest firestore.rules are published.'
      : e.message ?? fallback;

  /// The user's goals: unfinished first (nearest target date first), then
  /// finished ones (most recently finished first).
  static Stream<List<LearningGoal>> goals(String uid) {
    return _col(uid).snapshots().map((snap) {
      final list = snap.docs.map(LearningGoal.fromDoc).toList()
        ..sort((a, b) {
          if (a.isComplete != b.isComplete) return a.isComplete ? 1 : -1;
          if (a.isComplete) {
            return (b.completedAt ?? DateTime(2000)).compareTo(
              a.completedAt ?? DateTime(2000),
            );
          }
          final at = a.targetDate ?? DateTime(9999);
          final bt = b.targetDate ?? DateTime(9999);
          return at.compareTo(bt);
        });
      return list;
    });
  }

  static Stream<LearningGoal?> watch(String uid, String goalId) => _col(uid)
      .doc(goalId)
      .snapshots()
      .map((d) => d.exists ? LearningGoal.fromDoc(d) : null);

  /// A fresh id for a new milestone.
  static String newMilestoneId() =>
      DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  static String? validate(String title, List<Milestone> milestones) {
    if (title.trim().length < 3) {
      return 'Give your goal a title (at least 3 characters).';
    }
    if (milestones.isEmpty) return 'Add at least one milestone.';
    if (milestones.length > maxMilestones) {
      return 'Up to $maxMilestones milestones per goal.';
    }
    return null;
  }

  /// Creates a goal ([existing] == null) or saves changes to one.
  static Future<String?> save({
    LearningGoal? existing,
    required String title,
    required String description,
    required String subject,
    required DateTime? targetDate,
    required List<Milestone> milestones,
  }) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    final problem = validate(title, milestones);
    if (problem != null) return problem;

    final complete = milestones.every((m) => m.done);
    final data = <String, dynamic>{
      'title': title.trim(),
      'description': description.trim(),
      'subject': subject,
      'targetDate': targetDate == null ? null : Timestamp.fromDate(targetDate),
      'milestones': milestones.map((m) => m.toMap()).toList(),
      'status': complete ? 'completed' : 'active',
      'completedAt': complete
          ? (existing?.completedAt == null
                ? FieldValue.serverTimestamp()
                : Timestamp.fromDate(existing!.completedAt!))
          : null,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    try {
      if (existing == null) {
        await _col(
          uid,
        ).add({...data, 'createdAt': FieldValue.serverTimestamp()});
      } else {
        await _col(uid).doc(existing.id).update(data);
      }
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not save the goal.');
    }
  }

  /// Ticks or unticks one milestone. Returns null on success.
  static Future<String?> toggle(LearningGoal goal, Milestone m) async {
    final updated = [
      for (final x in goal.milestones)
        x.id == m.id
            ? x.copyWith(done: !x.done, doneAt: x.done ? null : DateTime.now())
            : x,
    ];
    return save(
      existing: goal,
      title: goal.title,
      description: goal.description,
      subject: goal.subject,
      targetDate: goal.targetDate,
      milestones: updated,
    );
  }

  static Future<String?> delete(LearningGoal goal) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    try {
      await _col(uid).doc(goal.id).delete();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not delete the goal.');
    }
  }
}
