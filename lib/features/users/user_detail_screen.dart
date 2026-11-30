import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../services/export_service.dart';
import '../../services/sms.dart';
import '../../widgets/common.dart';
import '../billing/collect_payment_sheet.dart';
import '../../l10n/strings.dart';

class UserDetailScreen extends ConsumerWidget {
  const UserDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sub = ref.watch(subscriberProvider(id));
    final profile = ref.watch(profileProvider).value;
    return sub.when(
      loading: () => Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(appBar: AppBar(), body: AsyncErrorView(e)),
      data: (s) {
        final status = s.status(profile?.reminderDays ?? 2);
        return Scaffold(
          appBar: AppBar(
            title: Text(s.fullName),
            actions: [
              IconButton(
                icon: Icon(Icons.edit),
                tooltip: context.t.edit,
                onPressed: () => context.push('/user/${s.id}/edit'),
              ),
              PopupMenuButton<String>(
                onSelected: (v) => _menu(context, ref, s, v),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'suspend', child: Text(s.isSuspended ? context.t.reactivate : context.t.suspendConnection)),
                  PopupMenuItem(value: 'delete', child: Text(context.t.deleteUser)),
                ],
              ),
            ],
          ),
          floatingActionButton: s.isSuspended
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => showCollectPaymentSheet(context, s),
                  icon: Icon(Icons.payments),
                  label: Text(context.t.collectAmount(rs(s.amountDue))),
                ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(child: StatusChip(status)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(rs(s.amountDue), style: Theme.of(context).textTheme.titleLarge),
                          ),
                        ),
                      ),
                    ]),
                    SizedBox(height: 8),
                    Text(context.t.nextBill(fmtDate(s.nextBillingDate))),
                    if (s.balance > 0) Text(context.t.includesBalance(rs(s.balance))),
                    SizedBox(height: 12),
                    // Call and SMS share the full width of the row.
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _call(context, s.phone),
                          icon: const Icon(Icons.call),
                          label: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t.call)),
                        ),
                      ),
                      // WhatsApp reminder – disabled for now. Uncomment (with _whatsapp below) to bring it back.
                      // if (s.hasWhatsapp) ...[
                      //   const SizedBox(width: 12),
                      //   Expanded(
                      //     child: FilledButton.tonalIcon(
                      //       onPressed: () => _whatsapp(context, s, profile?.companyName ?? ''),
                      //       icon: const Icon(Icons.chat),
                      //       label: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t.whatsappReminder)),
                      //     ),
                      //   ),
                      // ],
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () async {
                            List<SmsTemplate> templates;
                            try {
                              templates = await ref.read(smsTemplatesProvider.future);
                            } catch (_) {
                              templates = const []; // offline: fall back to the default reminder
                            }
                            if (!context.mounted) return;
                            await sendSmsToSubscriber(
                              context,
                              subscriber: s,
                              company: profile?.companyName ?? '',
                              templates: templates,
                            );
                          },
                          icon: const Icon(Icons.sms),
                          label: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t.sms)),
                        ),
                      ),
                    ]),
                  ]),
                ),
              ),
              _section(context, context.t.personal, [
                _kv(context.t.fatherHusband, s.fatherName),
                _kv(context.t.cnic, s.cnic, copy: true),
                _kv(context.t.phone, s.phone, copy: true),
                _kv(context.t.altPhone, s.phoneAlt),
                _kv(context.t.address, [s.address, s.area, s.city].where((e) => e != null && e.isNotEmpty).join(', ')),
              ]),
              _section(context, context.t.connection, [
                _kv(context.t.username, s.pppoeUsername, copy: true),
                _kv(context.t.password, s.pppoePassword, copy: true),
                _kv(context.t.type, context.t.connType(s.connectionType)),
                _kv(context.t.package, s.packageName),
                _kv(context.t.monthlyFee, rs(s.monthlyFee)),
                _kv(context.t.connectedOn, fmtDate(s.connectionDate)),
                _kv(context.t.mac, s.macAddress),
                _kv(context.t.staticIp, s.staticIp),
                _kv(context.t.boxPole, s.boxPole),
                _kv(context.t.router, s.routerOwner == 'company' ? context.t.companyOwned : context.t.customerOwned),
                _kv(context.t.installationFee, s.installationFee > 0 ? rs(s.installationFee) : null),
                _kv(context.t.securityDeposit, s.securityDeposit > 0 ? rs(s.securityDeposit) : null),
                _kv(context.t.notes, s.notes),
              ]),
              _section(context, context.t.documents, [
                Padding(
                  padding: EdgeInsets.all(12),
                  child: Row(children: [
                    Expanded(child: _DocThumb(path: s.cnicFrontPath, label: context.t.cnicFront)),
                    SizedBox(width: 8),
                    Expanded(child: _DocThumb(path: s.cnicBackPath, label: context.t.cnicBack)),
                    SizedBox(width: 8),
                    Expanded(child: _DocThumb(path: s.photoPath, label: context.t.photo)),
                  ]),
                ),
              ]),
              _PaymentHistory(subscriber: s),
            ],
          ),
        );
      },
    );
  }

  // WhatsApp reminder – disabled for now (see the commented-out chip above).
  // void _whatsapp(BuildContext context, Subscriber s, String company) => launchUrl(
  //       Uri.parse('https://wa.me/${toIntlPk(s.phone)}?text=${Uri.encodeComponent(renderSmsTemplate(context.t.defaultTemplateBody, smsValuesFor(s, company)))}'),
  //       mode: LaunchMode.externalApplication,
  //     );

  /// Opens the phone dialer with the customer's number filled in.
  Future<void> _call(BuildContext context, String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    bool opened;
    try {
      opened = await launchUrl(Uri(scheme: 'tel', path: digits));
    } catch (_) {
      opened = false;
    }
    if (!opened && context.mounted) showSnack(context, context.t.callUnavailable);
  }

  Future<void> _menu(BuildContext context, WidgetRef ref, Subscriber s, String action) async {
    final repo = ref.read(repoProvider);
    if (action == 'suspend') {
      await repo.setSuspended(s.id, !s.isSuspended);
      refreshAll(ref);
    } else if (action == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(context.t.deleteUserQ),
          content: Text(context.t.deleteUserBody(s.fullName)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(context.t.cancel)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(context.t.delete)),
          ],
        ),
      );
      if (ok == true) {
        await repo.deleteSubscriber(s);
        refreshAll(ref);
        if (context.mounted) context.pop();
      }
    }
  }

  Widget _section(BuildContext context, String title, List<Widget?> rows) {
    final items = rows.whereType<Widget>().toList();
    if (items.isEmpty) return SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        SizedBox(height: 6),
        Card(child: Column(children: items)),
      ]),
    );
  }

  Widget? _kv(String k, String? v, {bool copy = false}) {
    if (v == null || v.isEmpty) return null;
    return Builder(
      builder: (context) => ListTile(
        dense: true,
        title: Text(k, style: Theme.of(context).textTheme.bodySmall),
        subtitle: Text(v, style: Theme.of(context).textTheme.bodyLarge),
        trailing: copy
            ? IconButton(
                icon: Icon(Icons.copy, size: 18),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: v));
                  showSnack(context, context.t.copied(k));
                },
              )
            : null,
      ),
    );
  }
}

class _DocThumb extends ConsumerWidget {
  const _DocThumb({required this.path, required this.label});
  final String? path;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placeholder = Container(
      height: 80,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(Icons.image_not_supported_outlined),
    );
    return Column(children: [
      if (path == null)
        placeholder
      else
        FutureBuilder<String>(
          future: ref.read(repoProvider).signedUrl(path!),
          builder: (_, snap) {
            if (!snap.hasData) return placeholder;
            return GestureDetector(
              onTap: () => showDialog(
                context: context,
                builder: (_) => Dialog(child: InteractiveViewer(child: Image.network(snap.data!))),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(snap.data!, height: 80, width: double.infinity, fit: BoxFit.cover),
              ),
            );
          },
        ),
      SizedBox(height: 4),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ]);
  }
}

class _PaymentHistory extends ConsumerWidget {
  const _PaymentHistory({required this.subscriber});
  final Subscriber subscriber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payments = ref.watch(subscriberPaymentsProvider(subscriber.id));
    return Padding(
      padding: EdgeInsets.only(top: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.t.paymentHistory, style: Theme.of(context).textTheme.titleMedium),
        SizedBox(height: 6),
        payments.when(
          loading: () => LinearProgressIndicator(),
          error: (e, _) => Text('$e'),
          data: (list) => list.isEmpty
              ? Card(child: ListTile(title: Text(context.t.noPaymentsYet)))
              : Card(
                  child: Column(
                    children: list
                        .map((p) => ListTile(
                              title: Text('${rs(p.amount)} • ${context.t.method(p.method)}'),
                              subtitle: Text('${fmtDateTime(p.paidAt)}\n${context.t.forBill(fmtDate(p.periodDate))}'
                                  '${p.balanceAfter > 0 ? ' • ${context.t.balance(rs(p.balanceAfter))}' : ''}'),
                              isThreeLine: true,
                              trailing: IconButton(
                                icon: Icon(Icons.share),
                                tooltip: context.t.shareReceipt,
                                onPressed: () async {
                                  final profile = await ref.read(profileProvider.future);
                                  await ExportService.receipt(profile: profile, subscriber: subscriber, payment: p);
                                },
                              ),
                            ))
                        .toList(),
                  ),
                ),
        ),
      ]),
    );
  }
}
