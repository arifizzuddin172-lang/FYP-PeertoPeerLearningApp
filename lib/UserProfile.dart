import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

/// The app is for UniKL MIIT students, so every account gets this campus
/// automatically (no campus picker on Register or Edit profile).
const String defaultCampus = 'UNIKL MIIT';

const List<String> yearsOfStudy = ['Year 1', 'Year 2', 'Year 3', 'Year 4'];

/// Account roles. Mentor/mentee is not a role: every student can be a
/// mentee, and becomes a mentor by offering skills or setting availability.
class UserRole {
  static const student = 'student';
  static const admin = 'admin';
}

/// Account verification status, set by admins.
class AccountStatus {
  static const pending = 'pending';
  static const verified = 'verified';
  static const suspended = 'suspended';

  static const all = [pending, verified, suspended];

  static String label(String status) => switch (status) {
    pending => 'Pending',
    verified => 'Verified',
    suspended => 'Suspended',
    _ => status,
  };
}

/// A user document from `users/{uid}`.
class UserProfile {
  final String uid;
  final String fullName;
  final String email;
  final String studentId;
  final String university;
  final String yearOfStudy;
  final String avatarInitials;
  final String role;
  final String status;
  final String? statusReason;
  final DateTime? createdAt;

  /// When the user last opened their notifications (announcements newer
  /// than this count as unread).
  final DateTime? announcementsSeenAt;

  const UserProfile({
    required this.uid,
    required this.fullName,
    required this.email,
    required this.studentId,
    required this.university,
    required this.yearOfStudy,
    required this.avatarInitials,
    required this.role,
    required this.status,
    this.statusReason,
    this.createdAt,
    this.announcementsSeenAt,
  });

  bool get isAdmin => role == UserRole.admin;
  bool get isPending => status == AccountStatus.pending;
  bool get isVerified => status == AccountStatus.verified;
  bool get isSuspended => status == AccountStatus.suspended;

  /// Verified users can post, request sessions, etc. Pending users browse only.
  bool get canContribute => isVerified;

  factory UserProfile.fromMap(String uid, Map<String, dynamic>? data) {
    // No document at all (sign-up was interrupted): treat as pending.
    if (data == null) {
      return UserProfile(
        uid: uid,
        fullName: '',
        email: '',
        studentId: '',
        university: '',
        yearOfStudy: '',
        avatarInitials: 'ME',
        role: UserRole.student,
        status: AccountStatus.pending,
      );
    }
    return UserProfile(
      uid: uid,
      fullName: data['fullName'] as String? ?? '',
      email: data['email'] as String? ?? '',
      studentId: data['studentId'] as String? ?? '',
      university: data['university'] as String? ?? '',
      yearOfStudy: data['yearOfStudy'] as String? ?? '',
      avatarInitials: data['avatarInitials'] as String? ?? 'ME',
      role: data['role'] as String? ?? UserRole.student,
      // Accounts created before verification existed have no status field;
      // they are treated as already verified.
      status: data['status'] as String? ?? AccountStatus.verified,
      statusReason: data['statusReason'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      announcementsSeenAt: (data['announcementsSeenAt'] as Timestamp?)
          ?.toDate(),
    );
  }

  factory UserProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      UserProfile.fromMap(doc.id, doc.data());
}

/// Makes the signed-in user's profile available to every screen below
/// [AuthWrapper]: `UserScope.of(context)`.
class UserScope extends InheritedWidget {
  final UserProfile profile;

  const UserScope({super.key, required this.profile, required super.child});

  static UserProfile of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<UserScope>();
    assert(scope != null, 'UserScope.of() called outside AuthWrapper');
    return scope!.profile;
  }

  /// Null when called outside the signed-in part of the app.
  static UserProfile? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<UserScope>()?.profile;

  @override
  bool updateShouldNotify(UserScope oldWidget) =>
      oldWidget.profile.status != profile.status ||
      oldWidget.profile.role != profile.role ||
      oldWidget.profile.fullName != profile.fullName ||
      oldWidget.profile.statusReason != profile.statusReason;
}
