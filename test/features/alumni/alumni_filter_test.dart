import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/features/alumni/models/alumni_state.dart';

void main() {
  group('AlumniItem', () {
    final mentorBerlin = AlumniItem(
      id: 'a1',
      name: 'Tariq Hasan',
      batch: '3',
      company: 'Delivery Hero',
      currentPosition: 'Backend Engineer',
      city: 'Berlin',
      githubUrl: 'https://github.com/tariq',
      mentorshipBio: 'System design and Go interviews',
      areasOfExpertise: ['Backend', 'Go', 'Distributed Systems'],
      isOpenToMentor: true,
    );

    final nonMentorDhaka = AlumniItem(
      id: 'a2',
      name: 'Nadia Rahman',
      batch: '5',
      company: 'Brain Station 23',
      currentPosition: 'Flutter Developer',
      city: 'Dhaka',
      areasOfExpertise: ['Flutter', 'Mobile'],
      isOpenToMentor: false,
    );

    test('matchesFilter filters by mentorsOnly, batch, expertise, and search query', () {
      expect(mentorBerlin.matchesFilter(mentorsOnly: true), isTrue);
      expect(nonMentorDhaka.matchesFilter(mentorsOnly: true), isFalse);

      expect(mentorBerlin.matchesFilter(batchFilter: '3'), isTrue);
      expect(mentorBerlin.matchesFilter(batchFilter: '5'), isFalse);

      expect(nonMentorDhaka.matchesFilter(expertiseFilter: 'Flutter'), isTrue);
      expect(mentorBerlin.matchesFilter(expertiseFilter: 'Flutter'), isFalse);

      expect(mentorBerlin.matchesFilter(query: 'berlin'), isTrue);
      expect(nonMentorDhaka.matchesFilter(query: 'brain station'), isTrue);
    });

    test('fromJson and toJson preserve Phase 3 social & mentorship fields', () {
      final jsonMap = mentorBerlin.toJson();
      jsonMap['id'] = 'a1';
      final restored = AlumniItem.fromJson(jsonMap);

      expect(restored.githubUrl, 'https://github.com/tariq');
      expect(restored.city, 'Berlin');
      expect(restored.mentorshipBio, 'System design and Go interviews');
      expect(restored.isOpenToMentor, isTrue);
    });
  });
}
