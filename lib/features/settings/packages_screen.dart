import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../../l10n/strings.dart';

class PackagesScreen extends ConsumerWidget {
  const PackagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final packages = ref.watch(packagesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.t.internetPackages)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref, null),
        icon: Icon(Icons.add),
        label: Text(context.t.newPackage),
      ),
      body: packages.when(
        loading: () => Center(child: CircularProgressIndicator()),
        error: (e, _) => AsyncErrorView(e, onRetry: () => ref.invalidate(packagesProvider)),
        data: (list) => list.isEmpty
            ? Center(child: Text(context.t.noPackagesExample, textAlign: TextAlign.center))
            : ListView(
                children: list
                    .map((p) => ListTile(
                          leading: CircleAvatar(child: Text('${p.speedMbps}')),
                          title: Text(p.name),
                          subtitle: Text('${p.speedMbps} Mbps${p.isActive ? '' : ' • ${context.t.inactive}'}'),
                          trailing: Text(rs(p.price), style: TextStyle(fontWeight: FontWeight.bold)),
                          onTap: () => _edit(context, ref, p),
                        ))
                    .toList(),
              ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Package? p) async {
    final name = TextEditingController(text: p?.name ?? '');
    final speed = TextEditingController(text: p?.speedMbps.toString() ?? '');
    final price = TextEditingController(text: p?.price.round().toString() ?? '');
    var active = p?.isActive ?? true;
    final formKey = GlobalKey<FormState>();
    final digits = [FilteringTextInputFormatter.digitsOnly];

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          title: Text(p == null ? context.t.newPackage : context.t.editPackage),
          content: Form(
            key: formKey,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: name,
                decoration: InputDecoration(labelText: context.t.name, hintText: context.t.nameHint),
                validator: (v) => v!.trim().isEmpty ? context.t.required : null,
              ),
              SizedBox(height: 12),
              TextFormField(
                controller: speed,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: InputDecoration(labelText: context.t.speed, suffixText: 'Mbps'),
                validator: (v) => (int.tryParse(v!) ?? 0) > 0 ? null : context.t.required,
              ),
              SizedBox(height: 12),
              TextFormField(
                controller: price,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: InputDecoration(labelText: context.t.monthlyPrice, prefixText: context.t.rsPrefix),
                validator: (v) => v!.isEmpty ? context.t.required : null,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.t.statusActive),
                value: active,
                onChanged: (v) => setState(() => active = v),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(context.t.cancel)),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(c, true);
              },
              child: Text(context.t.save),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(repoProvider).savePackage(id: p?.id, values: {
        'name': name.text.trim(),
        'speed_mbps': int.parse(speed.text),
        'price': double.parse(price.text),
        'is_active': active,
      });
      ref.invalidate(packagesProvider);
    } catch (e) {
      if (context.mounted) showSnack(context, context.t.failed(e));
    }
  }
}
