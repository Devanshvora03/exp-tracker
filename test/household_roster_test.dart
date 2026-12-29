import 'package:flutter_test/flutter_test.dart';
import 'package:xp_track/data/household_roster.dart';
import 'package:xp_track/data/models/models.dart';

void main() {
  const keval = Profile(
    id: 'k1',
    email: 'keval@hearth.home',
    displayName: 'Keval',
    avatarColor: '#1B8A6B',
  );
  const kevalDup = Profile(
    id: 'k2',
    email: 'keval.old@example.com',
    displayName: 'Keval',
    avatarColor: '#1B8A6B',
  );
  const devansh = Profile(
    id: 'd1',
    email: 'devansh@hearth.home',
    displayName: 'Devansh',
    avatarColor: '#2B6CB0',
  );
  const devanshDup = Profile(
    id: 'd2',
    email: 'devansh.old@example.com',
    displayName: 'Devansh',
    avatarColor: '#2B6CB0',
  );
  const dhruvi = Profile(
    id: 'h1',
    email: 'dhruvi@hearth.home',
    displayName: 'Dhruvi',
    avatarColor: '#0E7490',
  );
  const dhruviDup = Profile(
    id: 'h2',
    email: 'dhruvi.old@example.com',
    displayName: 'Dhruvi',
    avatarColor: '#0E7490',
  );

  test('shows each household member once', () {
    final visible = HouseholdRoster.visible(
      [keval, devansh, dhruvi, kevalDup, devanshDup, dhruviDup],
      currentUserId: 'k1',
    );

    expect(visible.map((m) => m.displayName), ['Keval', 'Devansh', 'Dhruvi']);
    expect(visible.map((m) => m.id), ['k1', 'd1', 'h1']);
  });

  test('maps leftover duplicate ids onto the visible member', () {
    final rows = [keval, devansh, dhruvi, kevalDup, devanshDup, dhruviDup];
    final visible = HouseholdRoster.visible(rows, currentUserId: 'k1');
    final aliases = HouseholdRoster.aliases(rows, visible);

    expect(HouseholdRoster.canonicalId(aliases, 'k2'), 'k1');
    expect(HouseholdRoster.canonicalId(aliases, 'd2'), 'd1');
    expect(HouseholdRoster.canonicalId(aliases, 'h2'), 'h1');
  });
}
