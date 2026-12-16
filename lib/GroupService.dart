import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fyp1/NotificationService.dart';

/// Who can join a group.
class GroupVisibility {
  /// Anyone can join straight away.
  static const public = 'public';

  /// Students ask to join and the owner approves.
  static const private = 'private';
}

/// Whether students can see and use a group.
class GroupStatus {
  static const visible = 'visible';

  /// Closed by an admin: hidden from the list, no joining or new messages.
  static const closed = 'closed';
}

/// A study group, from the `groups` collection.
class StudyGroup {
  final String id;
  final String name;
  final String description;
  final String subject;
  final String visibility;
  final String ownerId;
  final String ownerName;
  final List<String> memberIds;
  final DateTime? createdAt;

  /// visible, or closed by an admin.
  final String status;
  final String closedReason;

  const StudyGroup({
    required this.id,
    required this.name,
    required this.description,
    required this.subject,
    required this.visibility,
    required this.ownerId,
    required this.ownerName,
    required this.memberIds,
    this.createdAt,
    this.status = GroupStatus.visible,
    this.closedReason = '',
  });

  bool get isPrivate => visibility == GroupVisibility.private;
  int get memberCount => memberIds.length;
  bool isMember(String uid) => memberIds.contains(uid);
  bool get isFull => memberIds.length >= GroupService.maxMembers;
  bool get isClosed => status == GroupStatus.closed;

  factory StudyGroup.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return StudyGroup(
      id: doc.id,
      name: d['name'] as String? ?? '',
      description: d['description'] as String? ?? '',
      subject: d['subject'] as String? ?? '',
      visibility: d['visibility'] as String? ?? GroupVisibility.public,
      ownerId: d['ownerId'] as String? ?? '',
      ownerName: d['ownerName'] as String? ?? '',
      memberIds: List<String>.from(d['memberIds'] ?? const []),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      status: d['status'] as String? ?? GroupStatus.visible,
      closedReason: d['closedReason'] as String? ?? '',
    );
  }
}

/// A request to join a private group: `groups/{id}/joinRequests/{userId}`.
class JoinRequest {
  final String userId;
  final String userName;
  final String message;
  final DateTime? createdAt;

  const JoinRequest({
    required this.userId,
    required this.userName,
    required this.message,
    this.createdAt,
  });

  factory JoinRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return JoinRequest(
      userId: doc.id,
      userName: d['userName'] as String? ?? '',
      message: d['message'] as String? ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// A message in a group's discussion: `groups/{id}/posts/{postId}`.
class GroupPost {
  final String id;
  final String authorId;
  final String authorName;
  final String body;
  final DateTime? createdAt;

  const GroupPost({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.body,
    this.createdAt,
  });

  factory GroupPost.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const {};
    return GroupPost(
      id: doc.id,
      authorId: d['authorId'] as String? ?? '',
      authorName: d['authorName'] as String? ?? '',
      body: d['body'] as String? ?? '',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class GroupService {
  static final _db = FirebaseFirestore.instance;
  static final _col = _db.collection('groups');

  static const maxMembers = 50;
  static const maxName = 60;
  static const maxDescription = 500;
  static const maxPost = 2000;

  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  static String _error(FirebaseException e, String fallback) =>
      e.code == 'permission-denied'
      ? 'Permission denied. Your account must be verified, and the latest '
            'firestore.rules must be published.'
      : e.message ?? fallback;

  // ---------------------------------------------------------------------------
  // Reading
  // ---------------------------------------------------------------------------

  /// All groups, newest first (sorted on the phone, no composite index).
  static Stream<List<StudyGroup>> groups() {
    return _col.where('status', isEqualTo: 'visible').snapshots().map((snap) {
      final list = snap.docs.map(StudyGroup.fromDoc).toList()
        ..sort(
          (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
            a.createdAt ?? DateTime.now(),
          ),
        );
      return list;
    });
  }

  /// Admins: every group, open and closed, newest first.
  static Stream<List<StudyGroup>> allGroups() {
    return _col.snapshots().map((snap) {
      final list = snap.docs.map(StudyGroup.fromDoc).toList()
        ..sort(
          (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
            a.createdAt ?? DateTime.now(),
          ),
        );
      return list;
    });
  }

  static Stream<StudyGroup?> watch(String id) => _col
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? StudyGroup.fromDoc(d) : null);

  /// Pending join requests (the owner sees these).
  static Stream<List<JoinRequest>> joinRequests(String groupId) {
    return _col.doc(groupId).collection('joinRequests').snapshots().map((s) {
      final list = s.docs.map(JoinRequest.fromDoc).toList()
        ..sort(
          (a, b) => (a.createdAt ?? DateTime.now()).compareTo(
            b.createdAt ?? DateTime.now(),
          ),
        );
      return list;
    });
  }

  /// Whether the signed-in user has a pending request for [groupId].
  static Stream<bool> hasRequested(String groupId, String uid) => _col
      .doc(groupId)
      .collection('joinRequests')
      .doc(uid)
      .snapshots()
      .map((d) => d.exists);

  /// Discussion messages, oldest first (members only).
  static Stream<List<GroupPost>> posts(String groupId) {
    return _col.doc(groupId).collection('posts').snapshots().map((s) {
      final list = s.docs.map(GroupPost.fromDoc).toList()
        ..sort(
          (a, b) => (a.createdAt ?? DateTime.now()).compareTo(
            b.createdAt ?? DateTime.now(),
          ),
        );
      return list;
    });
  }

  /// Names for a list of member ids (looked up from their profiles).
  static Future<Map<String, String>> memberNames(List<String> ids) async {
    final names = <String, String>{};
    for (var i = 0; i < ids.length; i += 30) {
      final chunk = ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30);
      final snap = await _db
          .collection('users')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in snap.docs) {
        names[doc.id] = doc.data()['fullName'] as String? ?? 'Student';
      }
    }
    return names;
  }

  // ---------------------------------------------------------------------------
  // Creating and membership
  // ---------------------------------------------------------------------------

  /// Creates a group with the signed-in user as owner and first member.
  /// Returns the new group's id, or throws a message string.
  static Future<String?> create({
    required String ownerName,
    required String name,
    required String description,
    required String subject,
    required String visibility,
  }) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    if (name.trim().length < 3) {
      return 'Give the group a name (at least 3 characters).';
    }
    try {
      await _col.add({
        'name': name.trim(),
        'description': description.trim(),
        'subject': subject,
        'visibility': visibility,
        'ownerId': uid,
        'ownerName': ownerName,
        'memberIds': [uid],
        'status': 'visible',
        'createdAt': FieldValue.serverTimestamp(),
      });
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not create the group.');
    }
  }

  /// Joins a public group and tells the owner.
  static Future<String?> join(StudyGroup g, {required String myName}) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    if (g.isFull) return 'This group is full.';
    try {
      final batch = _db.batch();
      batch.update(_col.doc(g.id), {
        'memberIds': FieldValue.arrayUnion([uid]),
      });
      NotificationService.addTo(
        batch,
        userId: g.ownerId,
        type: NotificationType.groupJoined,
        title: '$myName joined your group',
        body: g.name,
        refId: g.id,
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not join the group.');
    }
  }

  /// Leaves a group (owners can't leave; they delete the group instead).
  static Future<String?> leave(StudyGroup g) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    if (uid == g.ownerId) return 'Owners delete the group instead.';
    try {
      await _col.doc(g.id).update({
        'memberIds': FieldValue.arrayRemove([uid]),
      });
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not leave the group.');
    }
  }

  /// Asks to join a private group and tells the owner.
  static Future<String?> requestToJoin(
    StudyGroup g, {
    required String myName,
    required String message,
  }) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    if (g.isFull) return 'This group is full.';
    try {
      final batch = _db.batch();
      batch.set(_col.doc(g.id).collection('joinRequests').doc(uid), {
        'userId': uid,
        'userName': myName,
        'message': message.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      NotificationService.addTo(
        batch,
        userId: g.ownerId,
        type: NotificationType.groupJoinRequest,
        title: '$myName asked to join your group',
        body: message.trim().isEmpty
            ? g.name
            : '${g.name}\n"${message.trim()}"',
        refId: g.id,
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not send the request.');
    }
  }

  static Future<String?> cancelRequest(StudyGroup g) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    try {
      await _col.doc(g.id).collection('joinRequests').doc(uid).delete();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not cancel the request.');
    }
  }

  /// Owner approves [r]: adds them, removes the request, notifies them.
  static Future<String?> approve(StudyGroup g, JoinRequest r) async {
    if (g.isFull) return 'The group is full ($maxMembers members).';
    try {
      final batch = _db.batch();
      batch.update(_col.doc(g.id), {
        'memberIds': FieldValue.arrayUnion([r.userId]),
      });
      batch.delete(_col.doc(g.id).collection('joinRequests').doc(r.userId));
      NotificationService.addTo(
        batch,
        userId: r.userId,
        type: NotificationType.groupJoinApproved,
        title: 'You joined ${g.name}',
        body: '${g.ownerName} accepted your request.',
        refId: g.id,
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not approve the request.');
    }
  }

  /// Owner declines [r]: removes the request and notifies them.
  static Future<String?> decline(StudyGroup g, JoinRequest r) async {
    try {
      final batch = _db.batch();
      batch.delete(_col.doc(g.id).collection('joinRequests').doc(r.userId));
      NotificationService.addTo(
        batch,
        userId: r.userId,
        type: NotificationType.groupJoinDeclined,
        title: 'Request to join ${g.name} declined',
        body: 'You can look for another group in the Hub.',
        refId: g.id,
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not decline the request.');
    }
  }

  /// Owner removes a member.
  static Future<String?> removeMember(StudyGroup g, String userId) async {
    if (userId == g.ownerId) return "The owner can't be removed.";
    try {
      await _col.doc(g.id).update({
        'memberIds': FieldValue.arrayRemove([userId]),
      });
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not remove the member.');
    }
  }

  // ---------------------------------------------------------------------------
  // Admin management (admins can't join groups, only oversee them)
  // ---------------------------------------------------------------------------

  /// Admin closes an inappropriate group. It disappears from the list,
  /// nobody can join or post, and every member is told why.
  static Future<String?> close(StudyGroup g, String reason) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    try {
      final batch = _db.batch();
      batch.update(_col.doc(g.id), {
        'status': GroupStatus.closed,
        'closedReason': reason.trim(),
        'closedAt': FieldValue.serverTimestamp(),
        'closedBy': uid,
      });
      for (final member in g.memberIds) {
        NotificationService.addTo(
          batch,
          userId: member,
          type: NotificationType.groupClosed,
          title: '${g.name} was closed by an admin',
          body: reason.trim().isEmpty
              ? 'It broke the platform rules.'
              : reason.trim(),
          refId: g.id,
        );
      }
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not close the group.');
    }
  }

  /// Admin reopens a closed group and tells the owner.
  static Future<String?> reopen(StudyGroup g) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    try {
      final batch = _db.batch();
      batch.update(_col.doc(g.id), {
        'status': GroupStatus.visible,
        'closedReason': '',
        'closedAt': null,
        'closedBy': uid,
      });
      NotificationService.addTo(
        batch,
        userId: g.ownerId,
        type: NotificationType.groupReopened,
        title: '${g.name} was reopened',
        body: 'An admin reopened your group. Members can use it again.',
        refId: g.id,
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not reopen the group.');
    }
  }

  /// Admin removes a member and tells them.
  static Future<String?> adminRemoveMember(StudyGroup g, String userId) async {
    if (userId == g.ownerId) return "The owner can't be removed.";
    try {
      final batch = _db.batch();
      batch.update(_col.doc(g.id), {
        'memberIds': FieldValue.arrayRemove([userId]),
      });
      NotificationService.addTo(
        batch,
        userId: userId,
        type: NotificationType.groupRemoved,
        title: 'You were removed from ${g.name}',
        body: 'An admin removed you from this study group.',
        refId: g.id,
      );
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not remove the member.');
    }
  }

  static Future<String?> delete(StudyGroup g) async {
    try {
      await _col.doc(g.id).delete();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not delete the group.');
    }
  }

  // ---------------------------------------------------------------------------
  // Discussion
  // ---------------------------------------------------------------------------

  static Future<String?> post(
    StudyGroup g, {
    required String myName,
    required String body,
  }) async {
    final uid = _uid;
    if (uid == null) return 'You are not signed in.';
    final text = body.trim();
    if (text.isEmpty) return 'Write a message first.';
    try {
      await _col.doc(g.id).collection('posts').add({
        'authorId': uid,
        'authorName': myName,
        'body': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not send your message.');
    }
  }

  static Future<String?> deletePost(StudyGroup g, GroupPost p) async {
    try {
      await _col.doc(g.id).collection('posts').doc(p.id).delete();
      return null;
    } on FirebaseException catch (e) {
      return _error(e, 'Could not delete the message.');
    }
  }
}
