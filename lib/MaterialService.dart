import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart' show IconData, Icons;
import 'package:fyp1/NotificationService.dart';

/// Kinds of learning material.
///
/// Files can't be uploaded on the free Firebase (Spark) plan, so slides,
/// documents and videos are shared as links (Google Drive, Slides, Canva,
/// YouTube...). Notes are written directly in the app.
class MaterialKind {
  static const note = 'note';
  static const slides = 'slides';
  static const document = 'document';
  static const video = 'video';
  static const link = 'link';

  static const all = [note, slides, document, video, link];

  static bool isLink(String kind) => kind != note;

  static String label(String kind) => switch (kind) {
    note => 'Notes',
    slides => 'Slides',
    document => 'Document',
    video => 'Video',
    _ => 'Link',
  };

  static IconData icon(String kind) => switch (kind) {
    note => Icons.sticky_note_2_outlined,
    slides => Icons.slideshow_outlined,
    document => Icons.description_outlined,
    video => Icons.smart_display_outlined,
    _ => Icons.link_rounded,
  };
}

/// Moderation state (function 17 lets admins hide materials).
class MaterialStatus {
  static const visible = 'visible';
  static const hidden = 'hidden';
}

/// A shared learning material, from the `materials` collection.
class LearningMaterial {
  final String id;
  final String ownerId;
  final String ownerName;
  final String title;
  final String description;
  final String kind;
  final String subject;

  /// For link kinds (slides, document, video, link).
  final String url;

  /// For written notes.
  final String body;
  final String status;

  /// Why an admin hid it (empty otherwise).
  final String moderationReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const LearningMaterial({
    required this.id,
    required this.ownerId,
    required this.ownerName,
    required this.title,
    required this.description,
    required this.kind,
    required this.subject,
    required this.url,
    required this.body,
    required this.status,
    this.moderationReason = '',
    this.createdAt,
    this.updatedAt,
  });

  bool get isLink => MaterialKind.isLink(kind);
  bool get isHidden => status == MaterialStatus.hidden;

  factory LearningMaterial.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return LearningMaterial(
      id: doc.id,
      ownerId: d['ownerId'] as String? ?? '',
      ownerName: d['ownerName'] as String? ?? '',
      title: d['title'] as String? ?? '',
      description: d['description'] as String? ?? '',
      kind: d['kind'] as String? ?? MaterialKind.link,
      subject: d['subject'] as String? ?? '',
      url: d['url'] as String? ?? '',
      body: d['body'] as String? ?? '',
      status: d['status'] as String? ?? MaterialStatus.visible,
      moderationReason: d['moderationReason'] as String? ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class MaterialService {
  static final _col = FirebaseFirestore.instance.collection('materials');

  static const maxTitle = 100;
  static const maxDescription = 1000;
  static const maxBody = 10000;

  /// A link the app accepts: http(s), no spaces.
  static final linkPattern = RegExp(r'^https?://\S+$', caseSensitive: false);

  /// Visible materials, newest first (sorted on the phone, so no composite
  /// index is needed).
  static Stream<List<LearningMaterial>> visible() {
    return _col
        .where('status', isEqualTo: MaterialStatus.visible)
        .snapshots()
        .map((snap) {
          final list = snap.docs.map(LearningMaterial.fromDoc).toList()
            ..sort(
              (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
                a.createdAt ?? DateTime.now(),
              ),
            );
          return list;
        });
  }

  /// One material, live (null once it has been deleted).
  static Stream<LearningMaterial?> watch(String id) {
    return _col
        .doc(id)
        .snapshots()
        .map((doc) => doc.exists ? LearningMaterial.fromDoc(doc) : null);
  }

  /// Checks the form values. Returns null if fine, otherwise a message.
  static String? validate({
    required String title,
    required String kind,
    required String url,
    required String body,
  }) {
    final t = title.trim();
    if (t.length < 3) return 'Give it a title (at least 3 characters).';
    if (t.length > maxTitle) return 'Title is too long.';
    if (MaterialKind.isLink(kind)) {
      if (!linkPattern.hasMatch(url.trim())) {
        return 'Paste a full link starting with https://';
      }
    } else if (body.trim().isEmpty) {
      return 'Write your notes.';
    }
    return null;
  }

  /// Creates a new material ([existing] == null) or saves changes to one.
  /// Returns null on success, otherwise a message to show.
  static Future<String?> save({
    LearningMaterial? existing,
    required String ownerName,
    required String title,
    required String description,
    required String kind,
    required String subject,
    required String url,
    required String body,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'You are not signed in.';
    final problem = validate(title: title, kind: kind, url: url, body: body);
    if (problem != null) return problem;

    final isLink = MaterialKind.isLink(kind);
    final data = <String, dynamic>{
      'title': title.trim(),
      'description': description.trim(),
      'kind': kind,
      'subject': subject,
      // Only one of url / body is used, depending on the kind.
      'url': isLink ? url.trim() : '',
      'body': isLink ? '' : body.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    try {
      if (existing == null) {
        await _col.add({
          ...data,
          'ownerId': uid,
          'ownerName': ownerName,
          'status': MaterialStatus.visible,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await _col.doc(existing.id).update(data);
      }
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Permission denied. Your account must be verified, and the '
            'latest firestore.rules must be published.';
      }
      return e.message ?? 'Could not save the material.';
    }
  }

  static Future<String?> delete(LearningMaterial m) async {
    try {
      await _col.doc(m.id).delete();
      return null;
    } on FirebaseException catch (e) {
      return e.message ?? 'Could not delete the material.';
    }
  }

  // ---------------------------------------------------------------------------
  // Admin management (admins view and moderate, but don't share materials)
  // ---------------------------------------------------------------------------

  /// Every material, hidden ones included, newest first. Admins only.
  static Stream<List<LearningMaterial>> all() {
    return _col.snapshots().map((snap) {
      final list = snap.docs.map(LearningMaterial.fromDoc).toList()
        ..sort(
          (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
            a.createdAt ?? DateTime.now(),
          ),
        );
      return list;
    });
  }

  /// Hides ([hide] true) or restores a material and tells its owner why.
  static Future<String?> setHidden(
    LearningMaterial m, {
    required bool hide,
    String reason = '',
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return 'You are not signed in.';
    try {
      final batch = FirebaseFirestore.instance.batch();
      batch.update(_col.doc(m.id), {
        'status': hide ? MaterialStatus.hidden : MaterialStatus.visible,
        'moderationReason': hide ? reason.trim() : '',
        'moderatedAt': FieldValue.serverTimestamp(),
        'moderatedBy': uid,
      });
      NotificationService.addTo(
        batch,
        userId: m.ownerId,
        type: hide
            ? NotificationType.contentRemoved
            : NotificationType.contentRestored,
        title: hide
            ? 'Your material was hidden by an admin'
            : 'Your material is visible again',
        body: hide ? '"${m.title}"\nReason: ${reason.trim()}' : '"${m.title}"',
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      return _adminError(e, 'Could not update the material.');
    }
  }

  /// Deletes someone's material for good and tells them why.
  static Future<String?> adminDelete(LearningMaterial m, String reason) async {
    try {
      final batch = FirebaseFirestore.instance.batch();
      batch.delete(_col.doc(m.id));
      NotificationService.addTo(
        batch,
        userId: m.ownerId,
        type: NotificationType.contentRemoved,
        title: 'Your material was removed by an admin',
        body: '"${m.title}"\nReason: ${reason.trim()}',
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      return _adminError(e, 'Could not delete the material.');
    }
  }

  static String _adminError(FirebaseException e, String fallback) =>
      e.code == 'permission-denied'
      ? 'Permission denied. Only admins can do this, and the latest '
            'firestore.rules must be published.'
      : e.message ?? fallback;
}
