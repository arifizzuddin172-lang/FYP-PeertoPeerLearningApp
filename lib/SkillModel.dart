class SkillModel {
  final String id;

  /// uid of the student who posted it (the mentor for 'offering' posts).
  final String userId;
  final String studentName;
  final String university;
  final String avatarInitials;
  final String avatarColor;
  final String skillTitle;
  final String description;
  final String category;
  final String type; // 'offering' or 'seeking'
  final int rating;
  final int sessions;

  /// Reviews for this skill (function 11). [rating] is the rounded average.
  final int ratingCount;
  final double ratingSum;

  /// Average rating, e.g. 4.5. Falls back to [rating] for older posts.
  double get ratingAvg =>
      ratingCount > 0 ? ratingSum / ratingCount : rating.toDouble();

  const SkillModel({
    required this.id,
    this.userId = '',
    required this.studentName,
    required this.university,
    required this.avatarInitials,
    required this.avatarColor,
    required this.skillTitle,
    required this.description,
    required this.category,
    required this.type,
    required this.rating,
    required this.sessions,
    this.ratingCount = 0,
    this.ratingSum = 0,
  });

  /// From a `skills` document's data, plus its id.
  factory SkillModel.fromMap(String id, Map<String, dynamic> data) =>
      SkillModel(
        id: id,
        userId: data['userId'] as String? ?? '',
        studentName: data['studentName'] as String? ?? '',
        university: data['university'] as String? ?? '',
        avatarInitials: data['avatarInitials'] as String? ?? 'ME',
        avatarColor: data['avatarColor'] as String? ?? '#4F46E5',
        skillTitle: data['skillTitle'] as String? ?? '',
        description: data['description'] as String? ?? '',
        category: data['category'] as String? ?? '',
        type: data['type'] as String? ?? 'offering',
        rating: (data['rating'] as num?)?.toInt() ?? 0,
        sessions: (data['sessions'] as num?)?.toInt() ?? 0,
        ratingCount: (data['ratingCount'] as num?)?.toInt() ?? 0,
        ratingSum: (data['ratingSum'] as num?)?.toDouble() ?? 0,
      );
}

// Sample data
final List<SkillModel> sampleSkills = [
  const SkillModel(
    id: '1',
    studentName: 'Aisha Rahman',
    university: 'UNIKL MIIT',
    avatarInitials: 'AR',
    avatarColor: '#7C3AED',
    skillTitle: 'Python Programming',
    description:
        'I can help you with Python basics, data structures, and intro to data science. Great for beginners!',
    category: 'Programming',
    type: 'offering',
    rating: 5,
    sessions: 12,
  ),

  const SkillModel(
    id: '2',
    studentName: 'Hafiz Azman',
    university: 'UNIKL MIIT',
    avatarInitials: 'HA',
    avatarColor: '#D97706',
    skillTitle: 'Cybersecurity',
    description:
        'Teaching principle of cybersecurity and important of cybersecurity awareness.',
    category: 'Cybersecurity',
    type: 'offering',
    rating: 4,
    sessions: 15,
  ),
  const SkillModel(
    id: '3',
    studentName: 'Mei Ling',
    university: 'UNIKL MIIT',
    avatarInitials: 'ML',
    avatarColor: '#0891B2',
    skillTitle: 'Networking',
    description: 'Teaching network protocol and principle in networking.',
    category: 'Network',
    type: 'seeking',
    rating: 3,
    sessions: 4,
  ),
  const SkillModel(
    id: '4',
    studentName: 'Danial Yusuf',
    university: 'UNIKL MIIT',
    avatarInitials: 'DY',
    avatarColor: '#BE185D',
    skillTitle: 'Graphic design',
    description:
        'Show how to make graphic design with the right tools and to find creativity idea.',
    category: 'Multimedia',
    type: 'offering',
    rating: 5,
    sessions: 9,
  ),
];

// The category list lives in SkillCategory.dart (`skillCategories`) so the
// Post Skill screen and the Explore filter always use the same names.
