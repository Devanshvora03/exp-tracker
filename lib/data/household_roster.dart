import '../core/config.dart';
import 'models/models.dart';

/// Collapses leftover duplicate household profiles down to Keval, Devansh, and Dhruvi.
class HouseholdRoster {
  static List<Profile> visible(List<Profile> rows, {String? currentUserId}) {
    final picked = <String, Profile>{};

    for (final row in rows) {
      final account =
          HouseholdAccounts.byEmail(row.email) ?? HouseholdAccounts.byName(row.displayName);
      if (account == null) continue;
      final existing = picked[account.email];
      if (existing == null || row.id == currentUserId) {
        picked[account.email] = row;
      } else if (existing.id != currentUserId &&
          HouseholdAccounts.byEmail(row.email) != null &&
          HouseholdAccounts.byEmail(existing.email) == null) {
        picked[account.email] = row;
      }
    }

    return [
      for (final account in HouseholdAccounts.members)
        if (picked[account.email] != null) picked[account.email]!,
    ];
  }

  static Map<String, String> aliases(List<Profile> rows, List<Profile> visible) {
    final visibleIds = {for (final member in visible) member.id};
    final byEmail = {
      for (final member in visible) member.email.trim().toLowerCase(): member.id,
    };
    final byName = {
      for (final member in visible) member.displayName.trim().toLowerCase(): member.id,
    };
    final map = <String, String>{
      for (final member in visible) member.id: member.id,
    };

    for (final row in rows) {
      if (visibleIds.contains(row.id)) continue;
      final canonical =
          byEmail[row.email.trim().toLowerCase()] ?? byName[row.displayName.trim().toLowerCase()];
      if (canonical != null) map[row.id] = canonical;
    }
    return map;
  }

  static String canonicalId(Map<String, String> aliases, String id) => aliases[id] ?? id;
}
