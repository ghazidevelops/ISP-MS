import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/billing.dart';
import '../core/formatters.dart';
import '../l10n/strings.dart';
import '../models/models.dart';

/// Schedules billing reminders on the device.
///
/// Reminders are grouped per day ("3 bills due in 2 days: Ali Rs 2,500, …")
/// which keeps us under iOS's 64-pending-notification limit and avoids spam.
/// They are re-built every time the subscriber list loads, so collecting a
/// payment automatically removes that customer's upcoming reminder.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  Future<void>? _initFuture;
  static const _reminderHour = 10; // 10:00 AM local time
  static const _maxScheduled = 60;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'billing_reminders',
      'Billing reminders',
      channelDescription: 'Upcoming and due bills',
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(''),
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    if (kIsWeb) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Karachi'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    _ready = true;
  }

  Future<void> scheduleBillReminders(List<Subscriber> subs, int reminderDays, Tr t) async {
    await init();
    if (!_ready) return;
    await _plugin.cancelAll();

    final today = dateOnly(DateTime.now());
    // notifyDate → (title prefix, subscribers)
    final groups = <DateTime, List<(String, Subscriber)>>{};
    for (final s in subs.where((s) => !s.isSuspended)) {
      final bill = dateOnly(s.nextBillingDate);
      if (reminderDays > 0) {
        final before = bill.subtract(Duration(days: reminderDays));
        groups.putIfAbsent(before, () => []).add(('upcoming', s));
      }
      groups.putIfAbsent(bill, () => []).add(('today', s));
    }

    final dates = groups.keys.where((d) => !d.isBefore(today)).toList()..sort();
    var id = 0;
    for (final day in dates.take(_maxScheduled)) {
      var when = tz.TZDateTime(tz.local, day.year, day.month, day.day, _reminderHour);
      final now = tz.TZDateTime.now(tz.local);
      if (when.isBefore(now)) {
        // Today's 10 AM already passed — remind in a minute instead.
        if (day != today) continue;
        when = now.add(const Duration(minutes: 1));
      }
      final items = groups[day]!;
      final dueToday = items.where((e) => e.$1 == 'today').map((e) => e.$2).toList();
      final upcoming = items.where((e) => e.$1 == 'upcoming').map((e) => e.$2).toList();
      final lines = <String>[
        if (dueToday.isNotEmpty) t.notifDueToday,
        ...dueToday.map((s) => '• ${s.fullName} (${s.displayId}) – ${rs(s.amountDue)}'),
        if (upcoming.isNotEmpty) t.notifDueIn(reminderDays),
        ...upcoming.map((s) => '• ${s.fullName} (${s.displayId}) – ${rs(s.amountDue)}'),
      ];
      final total = items.fold(0.0, (a, e) => a + e.$2.amountDue);
      final first = items.first.$2;
      final title = items.length == 1
          ? t.notifSingle(first.fullName, rs(first.amountDue), items.first.$1 == 'today', fmtDate(first.nextBillingDate))
          : t.notifMany(items.length, rs(total));
      await _plugin.zonedSchedule(
        id: id++,
        title: title,
        body: lines.join('\n'),
        scheduledDate: when,
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
