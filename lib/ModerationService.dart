import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fyp1/NotificationService.dart';

/// Kinds of content that can be reported.
class ReportType {
  static const skill = 'skill';
  static const material = 'material';
  static const thread = 'thread';
  static const reply = 'reply';

  static String label(String t) => switch (t) {
    skill => 'Skill post',
    material => 'Learning material',
    thread => 'Forum thread',
    reply => 'Forum reply',
    _ => 'Content',
  };

  /// Skill posts have no hidden state, so they can only be deleted.
  static bool canHide(String t) => t != skill;
}

/// Why something was reported.
class ReportReason {
  static const spam = 'spam';
  static const inappropriate = 'inappropriate';
  static const harassment = 'harassment';
  static const wrongInfo = 'wrong_info';
  static const other = 'other';

  static const all = [spam, inappropriate, harassment, wrongInfo, other];

  static String label(String r) => switch (r) {
    spam => 'Spam or advertising',
    inappropriate => 'Inappropriate content',
    harassment => 'Harassment or bullying',
    wrongInfo => 'Wrong or misleading information',
    _ => 'Something else',
  };
}

/// What the admin decided.
class ReportAction {
  static const hidden = 'hidden';
  static const deleted = 'deleted';
  static const dismissed = 'dismissed';
  static const restored = 'restored';

  static String label(String a) => switch (a) {
    hidden => 'Hidden',
    deleted => 'Deleted',
    dismissed => 'Dismissed',
    restored => 'Restored',
    _ => a,
  };
}

/// One student's report, from the `reports` collection.
/// Id: `{type}_{contentId}_{reporterId}`, so each person reports an item
/// once.
class ContentReport {
  final String id;
  final String type;
  final String contentId;

  /// For replies: the thread they belong to.
  final String? parentId;
  final String title;
  final String preview;
  final String ownerId;
  final String ownerName;
  final String reason;
  final String details;
  final String reporterId;
  final String reporterName;
  final String status;
  final String? resolution;
  final DateTime? createdAt;
  final DateTime? resolvedAt;

  const ContentReport({
    required this.id,
    required this.type,
    required this.contentId,
    this.parentId,
    required this.title,
    required this.preview,
    required this.ownerId,
    required this.ownerName,
    required this.reason,
    required this.details,
    required this.reporterId,
    required this.reporterName,
    required this.status,
    this.resolution,
    this.createdAt,
    this.resolvedAt,
  });

  bool get isOpen => status == 'open';

  /// Reports about the same item share this key.
  String get contentKey => '${type}_$contentId';

  factory ContentReport.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return ContentReport(
      id: doc.id,
      type: d['type'] as String? ?? '',
      contentId: d['contentId'] as String? ?? '',
      parentId: d['parentId'] as String?,
      title: d['title'] as String? ?? '',
      preview: d['preview'] as String? ?? '',
      ownerId: d['ownerId'] as String? ?? '',
      ownerName: d['ownerName'] as String? ?? '',
      reason: d['reason'] as String? ?? ReportReason.other,
      details: d['details'] as String? ?? '',
      reporterId: d['reporterId'] as String? ?? '',
      reporterName: d['reporterName'] as String? ?? '',
      status: d['status'] as String? ?? 'open',
      resolution: d['resolution'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      resolvedAt: (d['resolvedAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// All reports about one item, shown as one card in the admin queue.
class ReportGroup {
  final List<ContentReport> reports;
  const ReportGroup(this.reports);

  ContentReport get first => reports.first;
  String get type => first.type;
  bool get isOpen => reports.any((r) => r.isOpen);

  /// Most recent activity, for sorting.
  DateTime get latest => reports
      .map((r) => r.resolvedAt ?? r.createdAt ?? DateTime(2000))
      .reduce((a, b) => a.isAfter(b) ? a : b);

  /// Reason counts, most common first, e.g. {spam: 2, other: 1}.
  List<MapEntry<String, int>> get reasonCounts {
    final m = <String, int>{};
    for (final r in reports) {
      m[r.reason] = (m[r.reason] ?? 0) + 1;
    }
    return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }
}

class ModerationService {
  static final _db = FirebaseFirestore.instance;
  static final _col = _db.collection('reports');

  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  static String reportId(String type, String contentId, String uid) =>
      '${type}_${contentId}_$uid';

  /// The document a report points at.
  static DocumentReference<Map<String, dynamic>> contentRef(
    String type,
    String contentId, {
    String? parentId,
  }) => switch (type) {
    ReportType.skill => _db.collection('skills').doc(contentId),
    ReportType.material => _db.collection('materials').doc(contentId),
    ReportType.thread => _db.collection('threads').doc(contentId),
    _ =>
      _db
          .collection('threads')
          .doc(parentId)
          .collection('replies')
          .doc(contentId),
  };

  // ---------------------------------------------------------------------------
  // Students
  // ---------------------------------------------------------------------------

  /// Whether the signed-in user already reported this item.
  static Future<bool> alreadyReported(String type, String contentId) async {
    final uid = _uid;
    if (uid == null) return false;
    try {
      final doc = await _col.doc(reportId(type, contentId, uid)).get();
      return doc.exists;
    } on FirebaseException {
      return false;
    }
  }

  /// Files a report. Returns null on success, otherwise a message.
  static Future<String?> report({
    required String type,
    required String contentId,
    String? parentId,
    required String title,
    required String preview,
    required String ownerId,
    required String ownerName,
    required String reason,
    required String details,
    required String reporterName,
  }) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    if (uid == ownerId) return "You can't report your own content.";
    final shortPreview = preview.length > 300
        ? '${preview.substring(0, 300)}…'
        : preview;
    try {
      await _col.doc(reportId(type, contentId, uid)).set({
        'type': type,
        'contentId': contentId,
        'parentId': parentId,
        'title': title,
        'preview': shortPreview,
        'ownerId': ownerId,
        'ownerName': ownerName,
        'reason': reason,
        'details': details.trim(),
        'reporterId': uid,
        'reporterName': reporterName,
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'You have already reported this, or the latest '
            'firestore.rules are not published.';
      }
      return e.message ?? 'Could not send the report.';
    }
  }

  // ---------------------------------------------------------------------------
  // Admins
  // ---------------------------------------------------------------------------

  /// All reports grouped by item: open groups first (newest first), then
  /// resolved ones. Sorted on the phone, so no composite index is needed.
  static Stream<List<ReportGroup>> groups() {
    return _col.snapshots().map((snap) {
      final byKey = <String, List<ContentReport>>{};
      for (final doc in snap.docs) {
        final r = ContentReport.fromDoc(doc);
        byKey.putIfAbsent(r.contentKey, () => []).add(r);
      }
      final groups = byKey.values.map(ReportGroup.new).toList()
        ..sort((a, b) {
          if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
          return b.latest.compareTo(a.latest);
        });
      return groups;
    });
  }

  /// Applies [action] to the reported item and closes its open reports, in
  /// one batch. Hiding or deleting notifies the owner.
  static Future<String?> resolve(
    ReportGroup group,
    String action, {
    String note = '',
  }) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    final r = group.first;
    final ref = contentRef(r.type, r.contentId, parentId: r.parentId);
    final threadRef = r.type == ReportType.reply && r.parentId != null
        ? _db.collection('threads').doc(r.parentId)
        : null;

    try {
      final batch = _db.batch();
      final moderation = {
        'moderatedAt': FieldValue.serverTimestamp(),
        'moderatedBy': uid,
      };

      switch (action) {
        case ReportAction.hidden:
          batch.update(ref, {'status': 'hidden', ...moderation});
          if (threadRef != null) {
            batch.update(threadRef, {
              'replyCount': FieldValue.increment(-1),
              ...moderation,
            });
          }
        case ReportAction.deleted:
          batch.delete(ref);
          if (threadRef != null) {
            batch.update(threadRef, {
              'replyCount': FieldValue.increment(-1),
              ...moderation,
            });
          }
        case ReportAction.restored:
          batch.update(ref, {'status': 'visible', ...moderation});
          if (threadRef != null) {
            batch.update(threadRef, {
              'replyCount': FieldValue.increment(1),
              ...moderation,
            });
          }
      }

      // Close every report about this item (open ones; for restore, mark
      // all as restored so the queue shows the latest decision).
      for (final report in group.reports) {
        if (action != ReportAction.restored && !report.isOpen) continue;
        batch.update(_col.doc(report.id), {
          'status': 'resolved',
          'resolution': action,
          'resolutionNote': note.trim(),
          'resolvedBy': uid,
          'resolvedAt': FieldValue.serverTimestamp(),
        });
      }

      if (action == ReportAction.hidden || action == ReportAction.deleted) {
        final what = ReportType.label(r.type).toLowerCase();
        NotificationService.addTo(
          batch,
          userId: r.ownerId,
          type: NotificationType.contentRemoved,
          title: action == ReportAction.hidden
              ? 'Your $what was hidden by an admin'
              : 'Your $what was removed by an admin',
          body: note.trim().isEmpty
              ? '"${r.title}" was reported and goes against the community '
                    'guidelines.'
              : '"${r.title}"\nReason: ${note.trim()}',
        );
      }
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'not-found') {
        return 'This item no longer exists. Dismiss the report instead.';
      }
      if (e.code == 'permission-denied') {
        return 'Permission denied. Check your account is an admin and the '
            'latest firestore.rules are published.';
      }
      return e.message ?? 'Could not apply the action.';
    }
  }
}
