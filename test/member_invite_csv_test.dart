import 'package:flutter_test/flutter_test.dart';
import 'package:voting_system_app/utils/member_invite_csv.dart';

void main() {
  group('parseMemberInvitesFromText', () {
    test('parses name, email lines', () {
      final list = parseMemberInvitesFromText(
        'Alice Smith, alice@example.com\nbob@example.com',
      );
      expect(list.length, 2);
      expect(list.first.email, 'alice@example.com');
      expect(list.first.name, 'Alice Smith');
      expect(list[1].name, isNull);
    });
  });

  group('parseMemberInvitesFromCsvRows', () {
    test('parses header name,email', () {
      final list = parseMemberInvitesFromCsvRows([
        ['name', 'email'],
        ['Bob Jones', 'bob@example.com'],
        ['Carol', 'carol@example.com'],
      ]);
      expect(list.length, 2);
      expect(list.first.name, 'Bob Jones');
      expect(list.first.email, 'bob@example.com');
    });

    test('parses email,name header order', () {
      final list = parseMemberInvitesFromCsvRows([
        ['email', 'name'],
        ['dave@example.com', 'Dave'],
      ]);
      expect(list.single.email, 'dave@example.com');
      expect(list.single.name, 'Dave');
    });
  });
}
