import 'package:flutter_test/flutter_test.dart';
import 'package:ims/core/calendar_events.dart';
import 'package:ims/models/models.dart';

Subscriber _s(String id, DateTime next, {DateTime? connected, bool suspended = false}) => Subscriber(
      id: id,
      fullName: id,
      cnic: '12345-1234567-1',
      phone: '0300-1234567',
      hasWhatsapp: false,
      connectionType: 'fiber',
      routerOwner: 'company',
      installationFee: 0,
      securityDeposit: 0,
      monthlyFee: 2500,
      connectionDate: connected ?? DateTime(2026, 1, next.day),
      nextBillingDate: next,
      balance: 0,
      isSuspended: suspended,
      createdAt: DateTime(2026),
    );

void main() {
  final today = DateTime(2026, 11, 14);

  test('current bill is overdue before today, due today/after', () {
    final ev = billEventsInRange(
      [_s('late', DateTime(2026, 11, 10)), _s('now', DateTime(2026, 11, 14)), _s('soon', DateTime(2026, 11, 20))],
      DateTime(2026, 11, 1),
      DateTime(2026, 11, 30),
      today: today,
    );
    final kinds = {for (final e in ev) e.subscriber.id: e.kind};
    expect(kinds['late'], BillKind.overdue);
    expect(kinds['now'], BillKind.due);
    expect(kinds['soon'], BillKind.due);
  });

  test('projects monthly renewals after the current bill', () {
    final ev = billEventsInRange([_s('a', DateTime(2026, 11, 20))], DateTime(2026, 11, 1), DateTime(2027, 2, 28), today: today);
    expect(ev.map((e) => (e.date, e.kind)).toList(), [
      (DateTime(2026, 11, 20), BillKind.due),
      (DateTime(2026, 12, 20), BillKind.upcoming),
      (DateTime(2027, 1, 20), BillKind.upcoming),
      (DateTime(2027, 2, 20), BillKind.upcoming),
    ]);
    expect(ev.where((e) => e.collectable).length, 1);
  });

  test('renewals keep the 31st anchor across short months', () {
    final ev = billEventsInRange(
      [_s('end', DateTime(2027, 1, 31), connected: DateTime(2026, 5, 31))],
      DateTime(2027, 2, 1),
      DateTime(2027, 3, 31),
      today: today,
    );
    expect(ev.map((e) => e.date), [DateTime(2027, 2, 28), DateTime(2027, 3, 31)]);
  });

  test('suspended customers are left out', () {
    expect(billEventsInRange([_s('x', DateTime(2026, 11, 20), suspended: true)], DateTime(2026, 11, 1), DateTime(2026, 11, 30)), isEmpty);
  });

  test('month grid covers whole weeks starting on the given weekday', () {
    final sunStart = monthGrid(DateTime(2026, 11), 0); // Nov 2026 starts on a Sunday
    expect(sunStart.first, DateTime(2026, 11, 1));
    expect(sunStart.length % 7, 0);
    final monStart = monthGrid(DateTime(2026, 11), 1);
    expect(monStart.first, DateTime(2026, 10, 26));
    expect(monStart.last.isAfter(DateTime(2026, 11, 29)), isTrue);
  });
}
