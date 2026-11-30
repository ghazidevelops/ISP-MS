import '../models/models.dart';
import 'billing.dart';

/// What a bill entry on the calendar represents.
enum BillKind {
  /// The billing date has passed and the bill is unpaid.
  overdue,

  /// The customer's current (unpaid) bill, due today or later.
  due,

  /// A future monthly renewal projected from the customer's billing day.
  upcoming,
}

class BillEvent {
  const BillEvent(this.subscriber, this.date, this.kind);
  final Subscriber subscriber;
  final DateTime date;
  final BillKind kind;

  /// Only the customer's current bill can be collected; projected renewals
  /// become collectable once the earlier bills are paid.
  bool get collectable => kind != BillKind.upcoming;
}

/// Bill entries for every day in [from]..[to] (inclusive).
///
/// Suspended customers are excluded. Each active customer contributes their
/// current bill (overdue or due) plus projected monthly renewals after it.
List<BillEvent> billEventsInRange(List<Subscriber> subs, DateTime from, DateTime to, {DateTime? today}) {
  final start = dateOnly(from), end = dateOnly(to), now = dateOnly(today ?? DateTime.now());
  final events = <BillEvent>[];
  for (final s in subs) {
    if (s.isSuspended) continue;
    var d = dateOnly(s.nextBillingDate);
    if (!d.isBefore(start) && !d.isAfter(end)) {
      events.add(BillEvent(s, d, d.isBefore(now) ? BillKind.overdue : BillKind.due));
    }
    // Project renewals forward (bounded so a corrupt date can't loop forever).
    for (var i = 0; i < 240 && !d.isAfter(end); i++) {
      d = nextBillDate(d, s.connectionDate.day);
      if (!d.isBefore(start) && !d.isAfter(end)) events.add(BillEvent(s, d, BillKind.upcoming));
    }
  }
  events.sort((a, b) => a.kind.index.compareTo(b.kind.index));
  return events;
}

/// Groups by calendar day.
Map<DateTime, List<T>> groupByDay<T>(Iterable<T> items, DateTime Function(T) dateOf) {
  final map = <DateTime, List<T>>{};
  for (final item in items) {
    map.putIfAbsent(dateOnly(dateOf(item)), () => []).add(item);
  }
  return map;
}

/// Calendar grid for [month]: whole weeks covering the month, starting on
/// [firstWeekday] (0 = Sunday … 6 = Saturday, as in MaterialLocalizations).
List<DateTime> monthGrid(DateTime month, int firstWeekday) {
  final first = DateTime(month.year, month.month, 1);
  final lead = (first.weekday % 7 - firstWeekday + 7) % 7; // DateTime.weekday: Mon=1..Sun=7
  final start = DateTime(first.year, first.month, 1 - lead);
  final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
  final cells = ((lead + daysInMonth) / 7).ceil() * 7;
  return List.generate(cells, (i) => DateTime(start.year, start.month, start.day + i));
}
