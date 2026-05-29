/// Parsed row for organization (or similar) email invitations.
class OrgMemberInvite {
  final String email;
  final String? name;

  const OrgMemberInvite({required this.email, this.name});

  @override
  bool operator ==(Object other) =>
      other is OrgMemberInvite &&
      other.email == email &&
      other.name == name;

  @override
  int get hashCode => Object.hash(email, name);
}

final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

bool isValidInviteEmail(String email) => _emailRe.hasMatch(email.trim().toLowerCase());

/// Parses pasted text: one invite per line (`email` or `name, email`).
List<OrgMemberInvite> parseMemberInvitesFromText(String raw) {
  final results = <OrgMemberInvite>[];
  final seen = <String>{};

  for (final line in raw.split(RegExp(r'\r?\n'))) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;

    final parts = trimmed.split(RegExp(r'[,;\t]')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) continue;

    String? name;
    String? email;

    if (parts.length == 1) {
      final only = parts.first;
      if (isValidInviteEmail(only)) {
        email = only.toLowerCase();
      } else {
        continue;
      }
    } else {
      final a = parts[0];
      final b = parts[1];
      if (isValidInviteEmail(a)) {
        email = a.toLowerCase();
        name = b;
      } else if (isValidInviteEmail(b)) {
        email = b.toLowerCase();
        name = a;
      } else {
        continue;
      }
    }

    if (seen.contains(email)) continue;
    seen.add(email);
    results.add(OrgMemberInvite(
      email: email,
      name: name?.isNotEmpty == true ? name : null,
    ));
  }

  return results;
}

/// Parses CSV bytes. Supports headers `name,email` or `email,name`, or email-only columns.
List<OrgMemberInvite> parseMemberInvitesFromCsvRows(List<List<dynamic>> rows) {
  if (rows.isEmpty) return const [];

  var startIndex = 0;
  int? nameCol;
  int? emailCol;

  final first = rows.first.map((c) => c.toString().trim().toLowerCase()).toList();
  final nameIdx = first.indexOf('name');
  final emailIdx = first.indexOf('email');
  if (nameIdx >= 0 && emailIdx >= 0) {
    nameCol = nameIdx;
    emailCol = emailIdx;
    startIndex = 1;
  } else if (first.length >= 2 &&
      isValidInviteEmail(first[1]) &&
      !isValidInviteEmail(first[0])) {
    nameCol = 0;
    emailCol = 1;
    startIndex = 1;
  } else if (first.length >= 2 &&
      isValidInviteEmail(first[0]) &&
      !isValidInviteEmail(first[1])) {
    emailCol = 0;
    nameCol = 1;
    startIndex = 1;
  }

  final results = <OrgMemberInvite>[];
  final seen = <String>{};

  for (var i = startIndex; i < rows.length; i++) {
    final row = rows[i];
    if (row.isEmpty) continue;

    String? email;
    String? name;

    if (emailCol != null && emailCol < row.length) {
      final cell = row[emailCol].toString().trim();
      if (isValidInviteEmail(cell)) email = cell.toLowerCase();
    }
    if (nameCol != null && nameCol < row.length) {
      final cell = row[nameCol].toString().trim();
      if (cell.isNotEmpty && !isValidInviteEmail(cell)) name = cell;
    }

    if (email == null) {
      for (final cell in row) {
        final s = cell.toString().trim();
        if (isValidInviteEmail(s)) {
          email = s.toLowerCase();
          break;
        }
      }
    }

    if (email == null || seen.contains(email)) continue;
    seen.add(email);

    if (name == null && row.length >= 2) {
      for (final cell in row) {
        final s = cell.toString().trim();
        if (s.isNotEmpty && !isValidInviteEmail(s) && s.toLowerCase() != email) {
          name = s;
          break;
        }
      }
    }

    results.add(OrgMemberInvite(email: email, name: name));
  }

  return results;
}
