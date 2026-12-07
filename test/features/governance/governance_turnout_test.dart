import 'package:flutter_test/flutter_test.dart';
import 'package:ShEC_CSE/features/governance/models/election_model.dart';
import 'package:ShEC_CSE/features/governance/services/governance_service.dart';

void main() {
  group('GovernanceService.computeElectionTurnout', () {
    final now = DateTime(2026, 12, 7);

    test('returns zero percentage while preserving votersCast when eligible voters is zero or negative', () {
      final election = Election(
        id: 'e1',
        title: 'EC 2026',
        createdAt: now,
        positions: [
          ElectionPosition(
            id: 'p1',
            electionId: 'e1',
            title: 'President',
            candidates: [
              ElectionCandidate(
                id: 'c1',
                positionId: 'p1',
                candidateId: 'u1',
                voteCount: 15,
                isApproved: true,
                declaredAt: now,
              ),
            ],
          ),
        ],
      );

      final zeroResult = GovernanceService.computeElectionTurnout(election, 0);
      expect(zeroResult.votersCast, 15);
      expect(zeroResult.percentage, 0.0);

      final negResult = GovernanceService.computeElectionTurnout(election, -5);
      expect(negResult.votersCast, 15);
      expect(negResult.percentage, 0.0);
    });

    test('returns zero turnout when election has no positions', () {
      final election = Election(
        id: 'e2',
        title: 'Empty Election',
        createdAt: now,
        positions: const [],
      );

      final result = GovernanceService.computeElectionTurnout(election, 100);
      expect(result.votersCast, 0);
      expect(result.percentage, 0.0);
    });

    test('uses maximum position ballot sum and clamps percentage to 100', () {
      final election = Election(
        id: 'e3',
        title: 'General Election',
        createdAt: now,
        positions: [
          ElectionPosition(
            id: 'p1',
            electionId: 'e3',
            title: 'President',
            candidates: [
              ElectionCandidate(
                id: 'c1',
                positionId: 'p1',
                candidateId: 'u1',
                voteCount: 30,
                isApproved: true,
                declaredAt: now,
              ),
              ElectionCandidate(
                id: 'c2',
                positionId: 'p1',
                candidateId: 'u2',
                voteCount: 20,
                isApproved: true,
                declaredAt: now,
              ),
            ],
          ),
          ElectionPosition(
            id: 'p2',
            electionId: 'e3',
            title: 'General Secretary',
            candidates: [
              ElectionCandidate(
                id: 'c3',
                positionId: 'p2',
                candidateId: 'u3',
                voteCount: 45,
                isApproved: true,
                declaredAt: now,
              ),
              ElectionCandidate(
                id: 'c4',
                positionId: 'p2',
                candidateId: 'u4',
                voteCount: 35,
                isApproved: true,
                declaredAt: now,
              ),
            ],
          ),
        ],
      );

      final result = GovernanceService.computeElectionTurnout(election, 100);
      expect(result.votersCast, 80);
      expect(result.percentage, closeTo(80.0, 0.001));

      final clamped = GovernanceService.computeElectionTurnout(election, 50);
      expect(clamped.votersCast, 80);
      expect(clamped.percentage, 100.0);
    });
  });
}
