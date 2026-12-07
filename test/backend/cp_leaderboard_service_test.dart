import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/backend/services/cp_leaderboard_service.dart';

void main() {
  group('CpLeaderboardService', () {
    test('parseCodeforcesResponse extracts OK user map keyed by lowercase handle', () {
      final raw = json.encode({
        'status': 'OK',
        'result': [
          {
            'handle': 'Tourist_BD',
            'rating': 1642,
            'maxRating': 1710,
            'rank': 'expert',
            'titlePhoto': 'https://userpic.codeforces.org/1/title.jpg',
          },
        ],
      });

      final parsed = CpLeaderboardService.parseCodeforcesResponse(raw);
      expect(parsed.containsKey('tourist_bd'), isTrue);
      expect(parsed['tourist_bd']!['rating'], 1642);
    });

    test('mergeAndSortLeaderboard ranks higher rating first and includes VJudge-only members', () {
      final profiles = [
        {
          'id': 'u1',
          'first_name': 'Rahim',
          'last_name': 'Uddin',
          'batch': '7',
          'codeforces_handle': 'rahim_cf',
          'vjudge_handle': '',
        },
        {
          'id': 'u2',
          'first_name': 'Karim',
          'last_name': 'Ahmed',
          'batch': '6',
          'codeforces_handle': 'Karim_CF',
          'vjudge_handle': 'karim_vj',
        },
        {
          'id': 'u3',
          'first_name': 'NoHandle',
          'last_name': 'User',
          'batch': '8',
          'codeforces_handle': '',
          'vjudge_handle': '',
        },
      ];

      final cfMap = {
        'rahim_cf': {'handle': 'rahim_cf', 'rating': 1250, 'maxRating': 1300, 'rank': 'pupil'},
        'karim_cf': {'handle': 'Karim_CF', 'rating': 1520, 'maxRating': 1580, 'rank': 'specialist'},
      };

      final sorted = CpLeaderboardService.mergeAndSortLeaderboard(profiles, cfMap);
      expect(sorted.length, 2);
      expect(sorted[0].name, 'Karim Ahmed');
      expect(sorted[0].rating, 1520);
      expect(sorted[1].name, 'Rahim Uddin');
      expect(sorted[1].rating, 1250);
    });

    test('parseCodeforcesResponse handles FAILED status safely', () {
      final raw = json.encode({'status': 'FAILED', 'comment': 'handles: User not found'});
      expect(CpLeaderboardService.parseCodeforcesResponse(raw), isEmpty);
    });
  });
}
