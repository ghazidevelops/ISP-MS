/// Pure billing rules — no Flutter / Supabase imports so they're easy to test.
/// Must stay in sync with `next_bill_date` in supabase/migrations/20261113000000_init.sql.
library;

enum SubscriberStatus { active, dueSoon, expired, suspended }

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// One month after [from], clamped to [anchorDay] (connection day of month).
DateTime nextBillDate(DateTime from, int anchorDay) {
  final y = from.month == 12 ? from.year + 1 : from.year;
  final m = from.month == 12 ? 1 : from.month + 1;
  final lastDay = DateTime(y, m + 1, 0).day;
  return DateTime(y, m, anchorDay < lastDay ? anchorDay : lastDay);
}

/// First billing date for a new connection.
DateTime firstBillDate(DateTime connectionDate) =>
    nextBillDate(dateOnly(connectionDate), connectionDate.day);

SubscriberStatus computeStatus({
  required DateTime nextBillingDate,
  required bool isSuspended,
  required int reminderDays,
  DateTime? today,
}) {
  if (isSuspended) return SubscriberStatus.suspended;
  final t = dateOnly(today ?? DateTime.now());
  final bill = dateOnly(nextBillingDate);
  if (t.isAfter(bill)) return SubscriberStatus.expired;
  if (bill.difference(t).inDays <= reminderDays) return SubscriberStatus.dueSoon;
  return SubscriberStatus.active;
}
