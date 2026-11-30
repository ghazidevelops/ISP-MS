import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/billing.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../billing/collect_payment_sheet.dart';
import '../users/users_screen.dart';
import '../../l10n/strings.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(dashboardProvider);
    final profile = ref.watch(profileProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t.greeting, style: Theme.of(context).textTheme.bodySmall),
          Text(profile?.companyName ?? context.t.dashboard),
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: context.t.settings,
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          refreshAll(ref);
          await ref.read(dashboardProvider.future);
        },
        child: stats.when(
          loading: () => Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(children: [AsyncErrorView(e, onRetry: () => refreshAll(ref))]),
          data: (d) => ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              _MonthCard(received: d.receivedThisMonth, receivable: d.receivable),
              SizedBox(height: 16),
              StatGrid(
                children: [
                  StatCard(
                    label: context.t.totalUsers,
                    value: '${d.total}',
                    icon: Icons.wifi,
                    onTap: () => _openUsers(ref, context, null),
                  ),
                  StatCard(
                    label: context.t.statusActive,
                    value: '${d.active}',
                    icon: Icons.check_circle_outline,
                    color: SubscriberStatus.active.color,
                    onTap: () => _openUsers(ref, context, SubscriberStatus.active),
                  ),
                  StatCard(
                    label: context.t.statusDueSoon,
                    value: '${d.dueSoon}',
                    icon: Icons.schedule,
                    color: SubscriberStatus.dueSoon.color,
                    onTap: () => _openUsers(ref, context, SubscriberStatus.dueSoon),
                  ),
                  StatCard(
                    label: context.t.statusExpired,
                    value: '${d.expired}',
                    icon: Icons.error_outline,
                    color: SubscriberStatus.expired.color,
                    onTap: () => _openUsers(ref, context, SubscriberStatus.expired),
                  ),
                ],
              ),
              SizedBox(height: 20),
              Text(context.t.billsToCollect, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              SizedBox(height: 8),
              if (d.upcoming.isEmpty)
                Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text(context.t.noBillsDue)),
                  ),
                )
              else
                ...d.upcoming.map((s) => _DueTile(s, profile?.reminderDays ?? 2)),
            ],
          ),
        ),
      ),
    );
  }

  void _openUsers(WidgetRef ref, BuildContext context, SubscriberStatus? status) {
    ref.read(usersFilterProvider.notifier).setStatus(status);
    context.go('/users');
  }
}

class _DueTile extends StatelessWidget {
  const _DueTile(this.s, this.reminderDays);
  final Subscriber s;
  final int reminderDays;

  @override
  Widget build(BuildContext context) {
    final status = s.status(reminderDays);
    final days = dateOnly(s.nextBillingDate).difference(dateOnly(DateTime.now())).inDays;
    final when = days == 0
        ? context.t.dueToday
        : days > 0
            ? context.t.dueInDays(days)
            : context.t.overdueDays(-days);
    return Card(
      margin: EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => context.push('/user/${s.id}'),
        leading: CircleAvatar(
          backgroundColor: status.color.withValues(alpha: 0.15),
          child: Icon(Icons.person, color: status.color),
        ),
        title: Text(s.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('${s.displayId} • $when\n${fmtDate(s.nextBillingDate)} • ${rs(s.amountDue)}'),
        isThreeLine: true,
        titleAlignment: ListTileTitleAlignment.center, // keep Collect vertically centred
        trailing: FilledButton.tonal(
          onPressed: () => showCollectPaymentSheet(context, s),
          child: Text(context.t.collect),
        ),
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.received, required this.receivable});
  final double received, receivable;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = received + receivable;
    final progress = total == 0 ? 0.0 : received / total;
    const white70 = TextStyle(color: Colors.white70, fontSize: 13);
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: [cs.primary, Color.lerp(cs.primary, Colors.black, 0.35)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(context.t.collectedThisMonth, style: white70),
        SizedBox(height: 4),
        Text(rs(received),
            style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
        SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: Colors.white24,
            color: Colors.white,
          ),
        ),
        SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(context.t.percentCollected((progress * 100).round()), style: white70)),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: context.t.stillToCollect, style: white70),
                TextSpan(text: rs(receivable), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              ]),
              textAlign: TextAlign.end,
            ),
          ),
        ]),
      ]),
    );
  }
}
