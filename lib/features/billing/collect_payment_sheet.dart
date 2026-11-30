import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/billing.dart';
import '../../core/formatters.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../services/export_service.dart';
import '../../widgets/common.dart';
import '../../l10n/strings.dart';

/// Bottom sheet to record a bill payment. Returns true when saved.
Future<bool?> showCollectPaymentSheet(BuildContext context, Subscriber s) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _CollectSheet(s),
    );

class _CollectSheet extends ConsumerStatefulWidget {
  const _CollectSheet(this.s);
  final Subscriber s;
  @override
  ConsumerState<_CollectSheet> createState() => _CollectSheetState();
}

class _CollectSheetState extends ConsumerState<_CollectSheet> {
  late final _amount = TextEditingController(text: widget.s.amountDue.round().toString());
  final _discount = TextEditingController(text: '0');
  final _note = TextEditingController();
  String _method = 'cash';
  bool _busy = false;

  double get _amt => double.tryParse(_amount.text) ?? 0;
  double get _disc => double.tryParse(_discount.text) ?? 0;
  double get _remaining => (widget.s.amountDue - _amt - _disc).clamp(0, double.infinity);

  Future<void> _save({required bool shareReceipt}) async {
    if (_amt < 0 || _disc < 0) return;
    setState(() => _busy = true);
    try {
      final payment = await ref.read(repoProvider).collectPayment(
            subscriberId: widget.s.id,
            amount: _amt,
            discount: _disc,
            method: _method,
            note: _note.text.trim().isEmpty ? null : _note.text.trim(),
          );
      refreshAll(ref);
      if (shareReceipt) {
        final profile = await ref.read(profileProvider.future);
        await ExportService.receipt(profile: profile, subscriber: widget.s, payment: payment);
      }
      if (mounted) {
        Navigator.pop(context, true);
        showSnack(context, context.t.collectedFrom(rs(_amt), widget.s.fullName));
      }
    } catch (e) {
      if (mounted) showSnack(context, context.t.failed(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final next = nextBillDate(s.nextBillingDate, s.connectionDate.day);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom + 16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(context.t.collectBill, style: Theme.of(context).textTheme.titleLarge),
          Text('${s.fullName} • ${s.displayId}'),
          SizedBox(height: 12),
          _line(context.t.monthlyFee, rs(s.monthlyFee)),
          if (s.balance > 0) _line(context.t.previousBalance, rs(s.balance)),
          _line(context.t.totalDue, rs(s.amountDue), bold: true),
          _line(context.t.billDate, fmtDate(s.nextBillingDate)),
          SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _amount,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: InputDecoration(labelText: context.t.amountReceived, prefixText: context.t.rsPrefix),
                onChanged: (_) => setState(() {}),
              ),
            ),
            SizedBox(width: 12),
            SizedBox(
              width: 120,
              child: TextField(
                controller: _discount,
                keyboardType: TextInputType.number,
                inputFormatters: digits,
                decoration: InputDecoration(labelText: context.t.discount, prefixText: context.t.rsPrefix),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ]),
          SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: paymentMethods.entries
                .map((e) => ChoiceChip(
                      label: Text(context.t.method(e.key)),
                      selected: _method == e.key,
                      onSelected: (_) => setState(() => _method = e.key),
                    ))
                .toList(),
          ),
          SizedBox(height: 12),
          TextField(controller: _note, decoration: InputDecoration(labelText: context.t.noteOptional)),
          SizedBox(height: 12),
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Column(children: [
                _line(context.t.remainingBalance, rs(_remaining), bold: _remaining > 0),
                _line(context.t.nextBillingDate, fmtDate(next), bold: true),
              ]),
            ),
          ),
          SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : () => _save(shareReceipt: true),
                icon: Icon(Icons.receipt),
                label: Text(context.t.saveReceipt),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _busy ? null : () => _save(shareReceipt: false),
                icon: _busy
                    ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(Icons.check),
                label: Text(context.t.save),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _line(String k, String v, {bool bold = false}) => Padding(
        padding: EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(k)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(v,
                textAlign: TextAlign.end, style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null),
          ),
        ]),
      );
}
