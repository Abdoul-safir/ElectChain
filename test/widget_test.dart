import 'package:flutter_test/flutter_test.dart';

import 'package:voting_system_app/models/election_model.dart';

void main() {
  group('ElectionModel.fromJson', () {
    test('parses a draft election row', () {
      final model = ElectionModel.fromJson({
        'id':                'a1b2c3d4-0000-0000-0000-000000000001',
        'organization_id':   'b2c3d4e5-0000-0000-0000-000000000002',
        'owner_id':          'c3d4e5f6-0000-0000-0000-000000000003',
        'title':             'Annual board election',
        'description':       'Pick a president',
        'start_at':          '2026-06-01T09:00:00Z',
        'end_at':            '2026-06-01T17:00:00Z',
        'status':            'draft',
        'hide_live_results': true,
        'created_at':        '2026-05-18T12:00:00Z',
      });

      expect(model.title,           equals('Annual board election'));
      expect(model.isDraft,         isTrue);
      expect(model.isOpen,          isFalse);
      expect(model.isClosed,        isFalse);
      expect(model.hideLiveResults, isTrue);
    });

    test('parses a closed election with final_results', () {
      final model = ElectionModel.fromJson({
        'id':                'a1b2c3d4-0000-0000-0000-000000000001',
        'organization_id':   'b2c3d4e5-0000-0000-0000-000000000002',
        'owner_id':          'c3d4e5f6-0000-0000-0000-000000000003',
        'title':             'Test',
        'start_at':          '2026-06-01T09:00:00Z',
        'end_at':            '2026-06-01T17:00:00Z',
        'status':            'closed',
        'hide_live_results': true,
        'closed_at':         '2026-06-01T17:05:00Z',
        'final_results':     {'cand1': {'name': 'Alice', 'vote_count': 42}},
        'total_votes':       42,
        'created_at':        '2026-05-18T12:00:00Z',
      });

      expect(model.isClosed,    isTrue);
      expect(model.totalVotes,  equals(42));
      expect(model.finalResults, isNotNull);
    });
  });
}
