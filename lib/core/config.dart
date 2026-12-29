/// Runtime configuration. Pass keys with `--dart-define` so they never live in source.
///
/// When either value is empty the app runs in local demo mode.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get useSupabase =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Shared household password. Passed with `--dart-define` so it never lives in source.
  static const householdPin = String.fromEnvironment('HOUSEHOLD_PIN');

  /// Supabase Auth rejects passwords shorter than 6 characters, so a short PIN is
  /// sent as [HOUSEHOLD_PASSWORD]. Users only ever type [householdPin].
  static const supabasePassword = String.fromEnvironment('HOUSEHOLD_PASSWORD');

  static const householdGroupId = '00000000-0000-0000-0000-000000000001';
  static const defaultCurrency = 'INR';
}

class HouseholdAccount {
  const HouseholdAccount({
    required this.name,
    required this.email,
    required this.color,
  });

  final String name;
  final String email;
  final String color;
}

/// The only three people who can sign in. The login screen shows names, not emails.
class HouseholdAccounts {
  static const members = [
    HouseholdAccount(name: 'Keval', email: 'keval@hearth.home', color: '#1B8A6B'),
    HouseholdAccount(name: 'Devansh', email: 'devansh@hearth.home', color: '#2B6CB0'),
    HouseholdAccount(name: 'Dhruvi', email: 'dhruvi@hearth.home', color: '#0E7490'),
  ];

  static HouseholdAccount? byName(String name) {
    final needle = name.trim().toLowerCase();
    for (final member in members) {
      if (member.name.toLowerCase() == needle) return member;
    }
    return null;
  }

  static HouseholdAccount? byEmail(String email) {
    final needle = email.trim().toLowerCase();
    for (final member in members) {
      if (member.email == needle) return member;
    }
    return null;
  }
}
