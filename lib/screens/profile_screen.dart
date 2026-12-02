import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../widgets/common.dart';
import 'login_screen.dart' show showApiError;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    // Refresh quietly in the background; cached data is shown meanwhile.
    context.read<AuthProvider>().refreshProfile().catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final u = auth.user;
    if (u == null) return const SizedBox.shrink();

    return ListView(children: [
      const SizedBox(height: 16),
      Center(
        child: CircleAvatar(
          radius: 40,
          child: Text(u.name.isEmpty ? '?' : u.name[0].toUpperCase(), style: const TextStyle(fontSize: 32)),
        ),
      ),
      const SizedBox(height: 8),
      Center(child: Text(u.name, style: Theme.of(context).textTheme.titleLarge)),
      Center(child: Text('${u.roleLabel} • ${u.tenant?.name ?? ''}')),
      const SizedBox(height: 8),
      InfoRow(Icons.email_outlined, 'Email', u.email),
      InfoRow(Icons.phone_outlined, 'Phone', u.phone),
      const Divider(),
      ListTile(
        leading: const Icon(Icons.edit_outlined),
        title: const Text('Edit profile'),
        onTap: () => _editProfile(context),
      ),
      ListTile(
        leading: const Icon(Icons.lock_reset),
        title: const Text('Change password'),
        onTap: () => _changePassword(context),
      ),
      const Divider(),
      ListTile(
        leading: const Icon(Icons.logout),
        title: const Text('Sign out'),
        onTap: () => auth.logout(),
      ),
      ListTile(
        leading: const Icon(Icons.devices_other),
        title: const Text('Sign out from all devices'),
        onTap: () => auth.logout(allDevices: true),
      ),
    ]);
  }

  Future<void> _editProfile(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final u = auth.user!;
    final name = TextEditingController(text: u.name);
    final email = TextEditingController(text: u.email);
    final phone = TextEditingController(text: u.phone ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit profile'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email (your login)')),
            TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok == true) {
      try {
        await auth.updateProfile(name: name.text.trim(), email: email.text.trim(), phone: phone.text.trim());
        if (context.mounted) showSnack(context, 'Profile updated.');
      } catch (e) {
        if (context.mounted) showApiError(context, e);
      }
    }
    name.dispose();
    email.dispose();
    phone.dispose();
  }

  Future<void> _changePassword(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final current = TextEditingController();
    final pass = TextEditingController();
    final confirm = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change password'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: current, obscureText: true, decoration: const InputDecoration(labelText: 'Current password')),
            TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'New password (min 8)')),
            TextField(controller: confirm, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm new password')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Change')),
        ],
      ),
    );

    if (ok == true) {
      try {
        await auth.changePassword(current: current.text, password: pass.text, confirmation: confirm.text);
        if (context.mounted) showSnack(context, 'Password changed. Other devices were signed out.');
      } catch (e) {
        if (context.mounted) showApiError(context, e);
      }
    }
    current.dispose();
    pass.dispose();
    confirm.dispose();
  }
}
