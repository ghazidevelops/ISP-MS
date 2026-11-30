import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../widgets/language_picker.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../../l10n/strings.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final email = ref.watch(supabaseProvider).auth.currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(context.t.settings)),
      body: profile.when(
        loading: () => Center(child: CircularProgressIndicator()),
        error: (e, _) => AsyncErrorView(e, onRetry: () => ref.invalidate(profileProvider)),
        data: (p) => ListView(padding: const EdgeInsets.only(bottom: 96), children: [
          const LanguageTile(),
          ListTile(
            leading: Icon(Icons.business),
            title: Text(context.t.companyDetails),
            subtitle: Text([p.companyName, p.companyPhone].whereType<String>().join(' • ')),
            onTap: () => _editCompany(context, ref, p),
          ),
          ListTile(
            leading: Icon(Icons.speed),
            title: Text(context.t.internetPackages),
            subtitle: Text(context.t.speedsPrices),
            onTap: () => context.push('/packages'),
          ),
          ListTile(
            leading: const Icon(Icons.sms_outlined),
            title: Text(context.t.smsTemplates),
            subtitle: Text(context.t.smsTemplatesHint),
            onTap: () => context.push('/sms-templates'),
          ),
          ListTile(
            leading: Icon(Icons.notifications_active_outlined),
            title: Text(context.t.remindBefore),
            subtitle: Text(p.reminderDays == 0 ? context.t.onlyOnDueDay : context.t.daysBeforeAndDue(p.reminderDays)),
            trailing: DropdownButton<int>(
              value: p.reminderDays,
              underline: SizedBox.shrink(),
              items: [0, 1, 2, 3, 5, 7].map((d) => DropdownMenuItem(value: d, child: Text('$d'))).toList(),
              onChanged: (d) async {
                await ref.read(repoProvider).updateProfile({'reminder_days': d});
                ref.invalidate(profileProvider);
                refreshAll(ref);
              },
            ),
          ),
          Divider(),
          ListTile(leading: Icon(Icons.person), title: Text(context.t.signedInAs), subtitle: Text(email)),
          ListTile(
            leading: Icon(Icons.logout),
            title: Text(context.t.signOut),
            onTap: () => ref.read(supabaseProvider).auth.signOut(),
          ),
        ]),
      ),
    );
  }

  Future<void> _editCompany(BuildContext context, WidgetRef ref, Profile p) async {
    final name = TextEditingController(text: p.companyName);
    final phone = TextEditingController(text: p.companyPhone ?? '');
    final address = TextEditingController(text: p.companyAddress ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.t.companyDetails),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: InputDecoration(labelText: context.t.companyName)),
          SizedBox(height: 12),
          TextField(controller: phone, decoration: InputDecoration(labelText: context.t.phone)),
          SizedBox(height: 12),
          TextField(controller: address, decoration: InputDecoration(labelText: context.t.address)),
          SizedBox(height: 8),
          Text(context.t.shownOnReceipts, style: TextStyle(fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(context.t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(context.t.save)),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(repoProvider).updateProfile({
        'company_name': name.text.trim().isEmpty ? 'My ISP' : name.text.trim(),
        'company_phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
        'company_address': address.text.trim().isEmpty ? null : address.text.trim(),
      });
      ref.invalidate(profileProvider);
    }
  }
}
