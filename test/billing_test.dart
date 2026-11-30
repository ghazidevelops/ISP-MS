import 'package:flutter_test/flutter_test.dart';
import 'package:ims/core/billing.dart';

void main() {
  group('nextBillDate', () {
    test('adds one month on same day', () {
      expect(nextBillDate(DateTime(2026, 1, 15), 15), DateTime(2026, 2, 15));
    });
    test('clamps 31st to end of February and restores in March', () {
      final feb = nextBillDate(DateTime(2026, 1, 31), 31);
      expect(feb, DateTime(2026, 2, 28));
      expect(nextBillDate(feb, 31), DateTime(2026, 3, 31));
    });
    test('leap year February', () {
      expect(nextBillDate(DateTime(2028, 1, 30), 30), DateTime(2028, 2, 29));
    });
    test('rolls over the year', () {
      expect(nextBillDate(DateTime(2026, 12, 10), 10), DateTime(2027, 1, 10));
    });
    test('firstBillDate is connection + 1 month', () {
      expect(firstBillDate(DateTime(2026, 11, 13, 17, 45)), DateTime(2026, 12, 13));
    });
  });

  group('computeStatus', () {
    final today = DateTime(2026, 11, 13);
    SubscriberStatus st(DateTime bill, {bool suspended = false}) =>
        computeStatus(nextBillingDate: bill, isSuspended: suspended, reminderDays: 2, today: today);

    test('active when bill is far away', () => expect(st(DateTime(2026, 11, 20)), SubscriberStatus.active));
    test('due soon within reminder window', () => expect(st(DateTime(2026, 11, 15)), SubscriberStatus.dueSoon));
    test('due today counts as due soon', () => expect(st(today), SubscriberStatus.dueSoon));
    test('expired after bill date', () => expect(st(DateTime(2026, 11, 12)), SubscriberStatus.expired));
    test('suspended overrides everything',
        () => expect(st(DateTime(2026, 11, 1), suspended: true), SubscriberStatus.suspended));
  });
}
