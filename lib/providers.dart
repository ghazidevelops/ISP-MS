import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/billing.dart';
import 'data/repository.dart';
import 'l10n/strings.dart';
import 'models/models.dart';
import 'services/notification_service.dart';

final supabaseProvider = Provider<SupabaseClient>((_) => Supabase.instance.client);
final repoProvider = Provider<Repository>((ref) => Repository(ref.watch(supabaseProvider)));

final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(supabaseProvider).auth.onAuthStateChange,
);

final profileProvider = FutureProvider<Profile>((ref) => ref.watch(repoProvider).profile());
final smsTemplatesProvider = FutureProvider<List<SmsTemplate>>((ref) => ref.watch(repoProvider).smsTemplates());
final packagesProvider = FutureProvider<List<Package>>((ref) => ref.watch(repoProvider).packages());

final subscribersProvider = FutureProvider<List<Subscriber>>((ref) async {
  final list = await ref.watch(repoProvider).subscribers();
  // Keep on-device reminders in sync whenever the list reloads.
  final profile = await ref.watch(profileProvider.future);
  NotificationService.instance.scheduleBillReminders(list, profile.reminderDays, ref.watch(trProvider));
  return list;
});

final subscriberProvider = FutureProvider.family<Subscriber, String>(
  (ref, id) => ref.watch(repoProvider).subscriber(id),
);

final subscriberPaymentsProvider = FutureProvider.family<List<Payment>, String>(
  (ref, id) => ref.watch(repoProvider).payments(subscriberId: id),
);

/// Dashboard numbers derived from the subscriber list + this month's payments.
class DashboardStats {
  final int total, active, dueSoon, expired, suspended;
  final double receivable, receivedThisMonth;
  final List<Subscriber> upcoming; // due soon + expired, soonest first
  const DashboardStats({
    required this.total, required this.active, required this.dueSoon, required this.expired,
    required this.suspended, required this.receivable, required this.receivedThisMonth,
    required this.upcoming,
  });
}

final dashboardProvider = FutureProvider<DashboardStats>((ref) async {
  final subs = await ref.watch(subscribersProvider.future);
  final profile = await ref.watch(profileProvider.future);
  final now = DateTime.now();
  final monthPayments = await ref.watch(repoProvider).payments(from: DateTime(now.year, now.month, 1), to: now);
  final endOfMonth = DateTime(now.year, now.month + 1, 0);

  var active = 0, dueSoon = 0, expired = 0, suspended = 0;
  var receivable = 0.0;
  final upcoming = <Subscriber>[];
  for (final s in subs) {
    switch (s.status(profile.reminderDays)) {
      case SubscriberStatus.active: active++;
      case SubscriberStatus.dueSoon: dueSoon++; upcoming.add(s);
      case SubscriberStatus.expired: expired++; upcoming.add(s);
      case SubscriberStatus.suspended: suspended++;
    }
    if (!s.isSuspended && !s.nextBillingDate.isAfter(endOfMonth)) receivable += s.amountDue;
  }
  upcoming.sort((a, b) => a.nextBillingDate.compareTo(b.nextBillingDate));
  return DashboardStats(
    total: subs.length, active: active, dueSoon: dueSoon, expired: expired, suspended: suspended,
    receivable: receivable,
    receivedThisMonth: monthPayments.fold(0.0, (a, p) => a + p.amount),
    upcoming: upcoming,
  );
});

/// Call after any write so every screen refreshes.
void refreshAll(WidgetRef ref) {
  ref.invalidate(subscribersProvider);
  ref.invalidate(subscriberProvider);
  ref.invalidate(subscriberPaymentsProvider);
  ref.invalidate(dashboardProvider);
  ref.invalidate(ledgerPaymentsProvider);
}

typedef DateRange = ({DateTime from, DateTime to});
final ledgerPaymentsProvider = FutureProvider.family<List<Payment>, DateRange>(
  (ref, r) => ref.watch(repoProvider).payments(from: r.from, to: r.to),
);
