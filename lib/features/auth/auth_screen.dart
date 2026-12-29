import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_logo.dart';
import '../../state/providers.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  static const _lastUserKey = 'hearth.last.user';

  final _password = TextEditingController();
  String _selected = HouseholdAccounts.members.first.name;
  bool _signingIn = false;

  @override
  void initState() {
    super.initState();
    _restoreLastUser();
  }

  Future<void> _restoreLastUser() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_lastUserKey);
    if (saved != null && HouseholdAccounts.byName(saved) != null && mounted) {
      setState(() => _selected = saved);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() => _signingIn = true);
    final ok = await ref.read(ledgerProvider).signIn(_selected, _password.text);
    if (ok) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastUserKey, _selected);
    }
    if (mounted) setState(() => _signingIn = false);
  }

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(ledgerProvider);
    final stone = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkStone
        : AppColors.stone;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 32),
              children: [
                const Center(child: AppLogo(size: 88)),
                const SizedBox(height: 20),
                Text(
                  'Hearth',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Track household expenses together.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(color: stone),
                ),
                const SizedBox(height: 36),
                DropdownButtonFormField<String>(
                  key: ValueKey(_selected),
                  initialValue: _selected,
                  decoration: const InputDecoration(labelText: 'Who are you?'),
                  items: [
                    for (final member in HouseholdAccounts.members)
                      DropdownMenuItem(value: member.name, child: Text(member.name)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _selected = value);
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _password,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(8),
                  ],
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(labelText: 'Password'),
                  onSubmitted: (_) => _signIn(),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _signingIn ? null : _signIn,
                  child: Text(_signingIn ? 'Signing in…' : 'Sign in'),
                ),
                if (ledger.error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    ledger.error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ],
                if (!AppConfig.useSupabase) ...[
                  const SizedBox(height: 28),
                  Text(
                    'Demo on this device. Pick Keval, Devansh, or Dhruvi and enter the household password.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: stone),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
