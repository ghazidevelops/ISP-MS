import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/billing.dart';
import '../../core/calendar_events.dart';
import '../../core/formatters.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../billing/collect_payment_sheet.dart';

// Dot colours, shared by the grid, the legend and the day list.
const _overdueColor = Color(0xFFDC2626);
const _dueColor = Color(0xFFF59E0B);
const _upcomingColor = Color(0xFF3B82F6);
const _paidColor = Color(0xFF16A34A);

Color _kindColor(BillKind k) => switch (k) {
      BillKind.overdue => _overdueColor,
      BillKind.due => _dueColor,
      BillKind.upcoming => _upcomingColor,
    };

/// Month calendar of bills: dots per day, tap a day to see and collect its bills.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});
  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selected = dateOnly(DateTime.now());

  void _changeMonth(int delta) => setState(() {
        _month = DateTime(_month.year, _month.month + delta);
        // Keep the selection inside the visible month.
        final last = DateTime(_month.year, _month.month + 1, 0).day;
        _selected = DateTime(_month.year, _month.month, _selected.day.clamp(1, last));
      });

  void _goToday() => setState(() {
        final now = DateTime.now();
        _month = DateTime(now.year, now.month);
        _selected = dateOnly(now);
      });

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final loc = MaterialLocalizations.of(context);
    final grid = monthGrid(_month, loc.firstDayOfWeekIndex);
    final range = (from: grid.first, to: grid.last);

    final subsAsync = ref.watch(subscribersProvider);
    final payments = ref.watch(ledgerPaymentsProvider(range)).value ?? const <Payment>[];
    final subs = subsAsync.value ?? const <Subscriber>[];

    final bills = groupByDay(billEventsInRange(subs, range.from, range.to), (e) => e.date);
    final paid = groupByDay(payments, (p) => p.paidAt.toLocal());

    return Scaffold(
      appBar: AppBar(
        title: Text(t.calendar),
        actions: [
          TextButton.icon(onPressed: _goToday, icon: const Icon(Icons.today), label: Text(t.presetToday)),
        ],
      ),
      body: subsAsync.hasError
          ? AsyncErrorView(subsAsync.error!, onRetry: () => refreshAll(ref))
          : RefreshIndicator(
              onRefresh: () async {
                refreshAll(ref);
                await ref.read(subscribersProvider.future);
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
                children: [
                  _MonthHeader(
                    label: loc.formatMonthYear(_month),
                    onPrev: () => _changeMonth(-1),
                    onNext: () => _changeMonth(1),
                  ),
                  if (subsAsync.isLoading) const LinearProgressIndicator(),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                      child: GestureDetector(
                        // Swipe left/right to change month (direction-aware for Urdu).
                        onHorizontalDragEnd: (d) {
                          final v = d.primaryVelocity ?? 0;
                          if (v.abs() < 200) return;
                          final rtl = Directionality.of(context) == TextDirection.rtl;
                          _changeMonth((v < 0) != rtl ? 1 : -1);
                        },
                        child: Column(children: [
                          _WeekdayRow(loc: loc),
                          for (var w = 0; w < grid.length; w += 7)
                            Row(children: [
                              for (final day in grid.sublist(w, w + 7))
                                Expanded(
                                  child: _DayCell(
                                    day: day,
                                    inMonth: day.month == _month.month,
                                    selected: day == _selected,
                                    bills: bills[day] ?? const [],
                                    hasPayments: (paid[day] ?? const []).isNotEmpty,
                                    onTap: () => setState(() {
                                      _selected = day;
                                      if (day.month != _month.month) _month = DateTime(day.year, day.month);
                                    }),
                                  ),
                                ),
                            ]),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const _Legend(),
                  const SizedBox(height: 16),
                  _DayDetails(
                    day: _selected,
                    bills: bills[_selected] ?? const [],
                    payments: paid[_selected] ?? const [],
                  ),
                ],
              ),
            ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.label, required this.onPrev, required this.onNext});
  final String label;
  final VoidCallback onPrev, onNext;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          IconButton(onPressed: onPrev, icon: const Icon(Icons.chevron_left), tooltip: '‹'),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(onPressed: onNext, icon: const Icon(Icons.chevron_right), tooltip: '›'),
        ]),
      );
}

class _WeekdayRow extends StatelessWidget {
  const _WeekdayRow({required this.loc});
  final MaterialLocalizations loc;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        );
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(loc.narrowWeekdays[(loc.firstDayOfWeekIndex + i) % 7], style: style),
              ),
            ),
          ),
      ]),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.selected,
    required this.bills,
    required this.hasPayments,
    required this.onTap,
  });

  final DateTime day;
  final bool inMonth, selected, hasPayments;
  final List<BillEvent> bills;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isToday = day == dateOnly(DateTime.now());
    final kinds = {for (final b in bills) b.kind};
    final dots = [
      if (kinds.contains(BillKind.overdue)) _overdueColor,
      if (kinds.contains(BillKind.due)) _dueColor,
      if (kinds.contains(BillKind.upcoming)) _upcomingColor,
      if (hasPayments) _paidColor,
    ];
    final numberColor = selected
        ? cs.onPrimary
        : isToday
            ? cs.primary
            : inMonth
                ? cs.onSurface
                : cs.onSurface.withValues(alpha: 0.35);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? cs.primary : null,
              border: isToday && !selected ? Border.all(color: cs.primary, width: 1.5) : null,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${day.day}',
                style: TextStyle(
                  color: numberColor,
                  fontWeight: selected || isToday ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
          SizedBox(
            height: 6,
            child: Opacity(
              opacity: inMonth ? 1 : 0.4,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final c in dots)
                    Container(
                      width: 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                    ),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget item(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Flexible(child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
        ]);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 6,
      children: [
        item(_overdueColor, t.calOverdue),
        item(_dueColor, t.calDue),
        item(_upcomingColor, t.calUpcoming),
        item(_paidColor, t.calPaid),
      ],
    );
  }
}

/// Everything on the selected day: bills to collect, payments, renewals.
class _DayDetails extends ConsumerWidget {
  const _DayDetails({required this.day, required this.bills, required this.payments});
  final DateTime day;
  final List<BillEvent> bills;
  final List<Payment> payments;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.t;
    final loc = MaterialLocalizations.of(context);
    final toCollect = bills.where((b) => b.collectable).toList();
    final upcoming = bills.where((b) => !b.collectable).toList();
    final dueTotal = toCollect.fold(0.0, (a, b) => a + b.subscriber.amountDue);
    final paidTotal = payments.fold(0.0, (a, p) => a + p.amount);
    final titleStyle = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(loc.formatFullDate(day), style: titleStyle),
      const SizedBox(height: 8),
      StatGrid(children: [
        StatCard(label: t.toCollect, value: rs(dueTotal), icon: Icons.schedule, color: _dueColor),
        StatCard(label: t.collected, value: rs(paidTotal), icon: Icons.payments_outlined, color: _paidColor),
      ]),
      const SizedBox(height: 16),
      if (bills.isEmpty && payments.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(t.nothingThisDay, textAlign: TextAlign.center),
          ),
        ),
      if (toCollect.isNotEmpty) ...[
        _SectionTitle(t.toCollect, toCollect.length, _dueColor),
        Card(
          child: Column(children: [
            for (final b in toCollect) _BillTile(event: b),
          ]),
        ),
        const SizedBox(height: 16),
      ],
      if (payments.isNotEmpty) ...[
        _SectionTitle(t.collected, payments.length, _paidColor),
        Card(
          child: Column(children: [
            for (final p in payments)
              ListTile(
                onTap: () => context.push('/user/${p.subscriberId}'),
                leading: const CircleAvatar(
                  backgroundColor: Color(0x2216A34A),
                  child: Icon(Icons.check, color: _paidColor),
                ),
                title: Text(p.subscriberName ?? t.deletedUser, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('${t.method(p.method)} • ${fmtDateTime(p.paidAt)}'),
                trailing: Text(rs(p.amount), style: const TextStyle(fontWeight: FontWeight.w700, color: _paidColor)),
              ),
          ]),
        ),
        const SizedBox(height: 16),
      ],
      if (upcoming.isNotEmpty) ...[
        _SectionTitle(t.calUpcoming, upcoming.length, _upcomingColor),
        Card(
          child: Column(children: [
            for (final b in upcoming) _BillTile(event: b),
          ]),
        ),
      ],
    ]);
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label, this.count, this.color);
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Flexible(child: Text('$label ($count)', style: Theme.of(context).textTheme.titleSmall)),
        ]),
      );
}

class _BillTile extends StatelessWidget {
  const _BillTile({required this.event});
  final BillEvent event;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final s = event.subscriber;
    final color = _kindColor(event.kind);
    final amount = event.collectable ? s.amountDue : s.monthlyFee;
    final status = switch (event.kind) {
      BillKind.overdue => t.overdueDays(dateOnly(DateTime.now()).difference(event.date).inDays),
      BillKind.due => event.date == dateOnly(DateTime.now()) ? t.dueToday : t.calDue,
      BillKind.upcoming => t.calUpcoming,
    };
    return ListTile(
      onTap: () => context.push('/user/${s.id}'),
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.15),
        child: Text(
          s.fullName.isEmpty ? '?' : s.fullName[0].toUpperCase(),
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
      ),
      title: Text(s.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${s.displayId} • $status\n${rs(amount)}'),
      isThreeLine: true,
      titleAlignment: ListTileTitleAlignment.center, // keep Collect vertically centred
      trailing: event.collectable
          ? FilledButton.tonal(
              onPressed: () => showCollectPaymentSheet(context, s),
              child: Text(t.collect),
            )
          : null,
    );
  }
}
