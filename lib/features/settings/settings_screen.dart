import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/widgets/member_avatar.dart';
import '../../state/providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(ledgerProvider);
    final theme = ref.watch(themeModeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text('Household', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final member in ledger.members)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: MemberAvatar(profile: member),
              title: Text(member.displayName),
              subtitle: Text(member.id == ledger.currentUser?.id ? 'Signed in' : 'Household member'),
              trailing: member.id == ledger.currentUser?.id ? const Text('You') : null,
            ),
          const Divider(height: 32),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Your name'),
            subtitle: Text(ledger.currentUser?.displayName ?? ''),
            onTap: () => _rename(context, ref),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Currency'),
            subtitle: Text(ledger.currency),
            onTap: () => _currency(context, ref),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Appearance'),
            subtitle: Text(switch (theme) {
              ThemeMode.light => 'Light',
              ThemeMode.dark => 'Dark',
              ThemeMode.system => 'Match device',
            }),
            onTap: () => _theme(context, ref),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Add a category'),
            onTap: () => _category(context, ref),
          ),
          const Divider(height: 32),
          Text(
            AppConfig.useSupabase
                ? 'Signed in as ${ledger.currentUser?.displayName ?? 'a household member'}. Keval, Devansh, and Dhruvi share this ledger on every phone and on the website.'
                : 'Demo mode stores data on this device. Connect Supabase to share it across phones and the website.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => ref.read(ledgerProvider).signOut(),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
  }

  Future<void> _rename(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController(text: ref.read(ledgerProvider).currentUser?.displayName);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Save')),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await ref.read(ledgerProvider).renameSelf(name);
    }
  }

  Future<void> _currency(BuildContext context, WidgetRef ref) async {
    final current = ref.read(ledgerProvider).currency;
    final next = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final code in ['INR', 'USD', 'EUR', 'GBP'])
              ListTile(
                title: Text(code),
                trailing: code == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, code),
              ),
          ],
        ),
      ),
    );
    if (next != null) await ref.read(ledgerProvider).setCurrency(next);
  }

  Future<void> _theme(BuildContext context, WidgetRef ref) async {
    final next = await showModalBottomSheet<ThemeMode>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: const Text('Match device'), onTap: () => Navigator.pop(context, ThemeMode.system)),
            ListTile(title: const Text('Light'), onTap: () => Navigator.pop(context, ThemeMode.light)),
            ListTile(title: const Text('Dark'), onTap: () => Navigator.pop(context, ThemeMode.dark)),
          ],
        ),
      ),
    );
    if (next != null) await ref.read(themeModeProvider.notifier).setMode(next);
  }

  Future<void> _category(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New category'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Add')),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      await ref.read(ledgerProvider).addCategory(name);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Category added')));
    }
  }
}
