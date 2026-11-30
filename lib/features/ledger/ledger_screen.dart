import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/billing.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../services/export_service.dart';
import '../../widgets/common.dart';
import '../../l10n/strings.dart';

class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({super.key});
  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  late DateRange _range = _thisMonth();
  String _preset = 'This month';
  bool _exporting = false;

  static DateRange _thisMonth() {
    final n = DateTime.now();
    return (from: DateTime(n.year, n.month, 1), to: DateTime(n.year, n.month + 1, 0));
  }

  void _setPreset(String p) {
    final n = DateTime.now();
    setState(() {
      _preset = p;
      _range = switch (p) {
        'Today' => (from: dateOnly(n), to: dateOnly(n)),
        'Last month' => (from: DateTime(n.year, n.month - 1, 1), to: DateTime(n.year, n.month, 0)),
        'This year' => (from: DateTime(n.year, 1, 1), to: DateTime(n.year, 12, 31)),
        _ => _thisMonth(),
      };
    });
  }

  Future<void> _customRange() async {
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(Duration(days: 365)),
      initialDateRange: DateTimeRange(start: _range.from, end: _range.to),
    );
    if (r != null) {
      setState(() {
        _preset = 'Custom';
        _range = (from: r.start, to: r.end);
      });
    }
  }

  String _presetLabel(BuildContext context, String p) => switch (p) {
        'Today' => context.t.presetToday,
        'Last month' => context.t.presetLastMonth,
        'This year' => context.t.presetThisYear,
        _ => context.t.presetThisMonth,
      };

  String get _periodLabel => '${fmtDate(_range.from)} – ${fmtDate(_range.to)}';

  Future<void> _export(bool pdf) async {
    setState(() => _exporting = true);
    try {
      final profile = await ref.read(profileProvider.future);
      final subs = await ref.read(subscribersProvider.future);
      final pays = await ref.read(ledgerPaymentsProvider(_range).future);
      if (pdf) {
        await ExportService.pdfReport(profile: profile, subscribers: subs, payments: pays, periodLabel: _periodLabel);
      } else {
        await ExportService.excelReport(profile: profile, subscribers: subs, payments: pays, periodLabel: _periodLabel);
      }
    } catch (e) {
      if (mounted) showSnack(context, context.t.exportFailed(e));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final payments = ref.watch(ledgerPaymentsProvider(_range));
    final subs = ref.watch(subscribersProvider).value ?? <Subscriber>[];
    final reminderDays = ref.watch(profileProvider).value?.reminderDays ?? 2;

    final billable = subs.where((s) => !s.isSuspended);
    // Receivable in range = bills falling due in the selected period (plus carried balances).
    final receivable = billable
        .where((s) => !s.nextBillingDate.isBefore(_range.from) && !s.nextBillingDate.isAfter(_range.to))
        .fold(0.0, (a, s) => a + s.amountDue);
    final outstanding = billable
        .where((s) => s.status(reminderDays) == SubscriberStatus.expired)
        .fold(0.0, (a, s) => a + s.amountDue);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t.ledger),
        actions: [
          if (_exporting)
            Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else
            PopupMenuButton<bool>(
              icon: Icon(Icons.ios_share),
              tooltip: context.t.exportReport,
              onSelected: _export,
              itemBuilder: (_) => [
                PopupMenuItem(value: true, child: ListTile(leading: Icon(Icons.picture_as_pdf), title: Text(context.t.exportPdf))),
                PopupMenuItem(value: false, child: ListTile(leading: Icon(Icons.table_chart), title: Text(context.t.exportExcel))),
              ],
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          refreshAll(ref);
          await ref.read(ledgerPaymentsProvider(_range).future);
        },
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            SizedBox(
              height: 40,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final p in ['Today', 'This month', 'Last month', 'This year'])
                  Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: ChoiceChip(label: Text(_presetLabel(context, p)), selected: _preset == p, onSelected: (_) => _setPreset(p)),
                  ),
                ActionChip(
                  avatar: Icon(Icons.date_range, size: 18),
                  label: Text(_preset == 'Custom' ? _periodLabel : context.t.presetCustom),
                  onPressed: _customRange,
                ),
              ]),
            ),
            SizedBox(height: 4),
            Text(_periodLabel, style: Theme.of(context).textTheme.bodySmall),
            SizedBox(height: 12),
            payments.when(
              loading: () => Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => AsyncErrorView(e),
              data: (list) {
                final received = list.fold(0.0, (a, p) => a + p.amount);
                final discounts = list.fold(0.0, (a, p) => a + p.discount);
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  StatGrid(
                    children: [
                      StatCard(label: context.t.totalConnections, value: '${subs.length}', icon: Icons.router),
                      StatCard(label: context.t.receivablePeriod, value: rs(receivable), icon: Icons.account_balance_wallet_outlined),
                      StatCard(
                        label: context.t.receivedPayments(list.length),
                        value: rs(received),
                        icon: Icons.payments_outlined,
                        color: SubscriberStatus.active.color,
                      ),
                      StatCard(
                        label: context.t.outstandingOverdue,
                        value: rs(outstanding),
                        icon: Icons.warning_amber,
                        color: SubscriberStatus.expired.color,
                      ),
                    ],
                  ),
                  if (discounts > 0) ...[
                    SizedBox(height: 8),
                    Text(context.t.discountsGiven(rs(discounts)), style: Theme.of(context).textTheme.bodySmall),
                  ],
                  SizedBox(height: 20),
                  Text(context.t.transactions, style: Theme.of(context).textTheme.titleMedium),
                  SizedBox(height: 8),
                  if (list.isEmpty)
                    Card(child: Padding(padding: EdgeInsets.all(24), child: Center(child: Text(context.t.noPaymentsPeriod))))
                  else
                    Card(
                      child: Column(
                        children: list
                            .map((p) => ListTile(
                                  onTap: () => context.push('/user/${p.subscriberId}'),
                                  title: Text(p.subscriberName ?? context.t.deletedUser),
                                  subtitle: Text('${p.subscriberUsername ?? ''} • ${context.t.method(p.method)}\n'
                                      '${fmtDateTime(p.paidAt)}'),
                                  isThreeLine: true,
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(rs(p.amount),
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold, color: SubscriberStatus.active.color)),
                                      if (p.balanceAfter > 0)
                                        Text(context.t.balShort(rs(p.balanceAfter)),
                                            style: TextStyle(fontSize: 11, color: SubscriberStatus.expired.color)),
                                    ],
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}
