class AlumniItem {
  final String id;
  final String? userId;
  final String name;
  final String email;
  final String phone;
  final String imagePath;
  final String batch;
  final String session;
  final String passingYear;
  final String currentPosition;
  final String company;
  final List<String> areasOfExpertise;
  final String linkedinUrl;
  final String githubUrl;
  final String city;
  final String mentorshipBio;
  final bool isOpenToMentor;
  final bool isApproved;
  final bool isVisible;
  final String createdByName;

  AlumniItem({
    required this.id,
    this.userId,
    required this.name,
    this.email = '',
    this.phone = '',
    this.imagePath = '',
    this.batch = '',
    this.session = '',
    this.passingYear = '',
    this.currentPosition = '',
    this.company = '',
    this.areasOfExpertise = const [],
    this.linkedinUrl = '',
    this.githubUrl = '',
    this.city = '',
    this.mentorshipBio = '',
    this.isOpenToMentor = false,
    this.isApproved = false,
    this.isVisible = true,
    this.createdByName = '',
  });

  bool matchesFilter({
    String query = '',
    String batchFilter = 'All',
    bool mentorsOnly = false,
    String expertiseFilter = 'All',
  }) {
    if (mentorsOnly && !isOpenToMentor) return false;
    if (batchFilter != 'All' && batch.trim() != batchFilter.trim()) return false;
    if (expertiseFilter != 'All') {
      final hasExp = areasOfExpertise.any(
        (e) => e.toLowerCase().contains(expertiseFilter.toLowerCase()),
      );
      if (!hasExp) return false;
    }

    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;

    return name.toLowerCase().contains(q) ||
        company.toLowerCase().contains(q) ||
        currentPosition.toLowerCase().contains(q) ||
        city.toLowerCase().contains(q) ||
        batch.toLowerCase().contains(q) ||
        areasOfExpertise.any((e) => e.toLowerCase().contains(q));
  }

  factory AlumniItem.fromJson(Map<String, dynamic> json) {
    final expertiseRaw = json['areas_of_expertise'];
    final List<String> expertise;
    if (expertiseRaw is List) {
      expertise = expertiseRaw.map((e) => e.toString()).toList();
    } else {
      expertise = [];
    }

    return AlumniItem(
      id: json['id'] as String,
      userId: json['user_id'] as String?,
      name: json['name'] as String,
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      imagePath: json['image_path'] as String? ?? '',
      batch: json['batch'] as String? ?? '',
      session: json['session'] as String? ?? '',
      passingYear: json['passing_year'] as String? ?? '',
      currentPosition: json['current_position'] as String? ?? '',
      company: json['company'] as String? ?? '',
      areasOfExpertise: expertise,
      linkedinUrl: json['linkedin_url'] as String? ?? '',
      githubUrl: json['github_url'] as String? ?? '',
      city: json['city'] as String? ?? '',
      mentorshipBio: json['mentorship_bio'] as String? ?? '',
      isOpenToMentor: json['is_open_to_mentor'] as bool? ?? false,
      isApproved: json['is_approved'] as bool? ?? false,
      isVisible: json['is_visible'] as bool? ?? true,
      createdByName: json['created_by_name'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'name': name,
      'email': email,
      'phone': phone,
      'image_path': imagePath,
      'batch': batch,
      'session': session,
      'passing_year': passingYear,
      'current_position': currentPosition,
      'company': company,
      'areas_of_expertise': areasOfExpertise,
      'linkedin_url': linkedinUrl,
      if (githubUrl.isNotEmpty) 'github_url': githubUrl,
      if (city.isNotEmpty) 'city': city,
      if (mentorshipBio.isNotEmpty) 'mentorship_bio': mentorshipBio,
      'is_open_to_mentor': isOpenToMentor,
      'is_approved': isApproved,
      'is_visible': isVisible,
      'created_by_name': createdByName,
    };
  }
}
