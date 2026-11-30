// Renders every screen on a small phone at the app's maximum text scale
// (1.3×, the cap applied in main.dart) in English and Urdu, with long,
// realistic data. Any RenderFlex overflow or layout exception fails the test.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ims/core/billing.dart';
import 'package:ims/core/theme.dart';
import 'package:ims/features/auth/login_screen.dart';
import 'package:ims/features/billing/collect_payment_sheet.dart';
import 'package:ims/features/calendar/calendar_screen.dart';
import 'package:ims/features/dashboard/dashboard_screen.dart';
import 'package:ims/features/ledger/ledger_screen.dart';
import 'package:ims/features/settings/packages_screen.dart';
import 'package:ims/features/settings/settings_screen.dart';
import 'package:ims/features/settings/sms_templates_screen.dart';
import 'package:ims/features/shell/home_shell.dart';
import 'package:ims/features/users/user_detail_screen.dart';
import 'package:ims/features/users/user_form_screen.dart';
import 'package:ims/features/users/users_screen.dart';
import 'package:ims/l10n/strings.dart';
import 'package:ims/models/models.dart';
import 'package:ims/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ───────────── Fake data (deliberately long) ─────────────

final _today = dateOnly(DateTime.now());

Subscriber _sub(String id, {int dueInDays = 1, double balance = 1500, bool suspended = false, String? username}) =>
    Subscriber(
      id: id,
      fullName: 'Muhammad Abdul Rehman Qureshi Siddiqui',
      fatherName: 'Abdul Ghafoor Qureshi Siddiqui',
      cnic: '35202-1234567-1',
      phone: '0300-1234567',
      phoneAlt: '0321-7654321',
      hasWhatsapp: true,
      address: 'House 123-B, Street 45, Block C-II',
      area: 'Gulshan-e-Iqbal Block 13-D',
      city: 'Karachi',
      pppoeUsername: username,
      pppoePassword: 'p@ssw0rd-very-long',
      connectionType: 'fiber',
      macAddress: 'AA:BB:CC:DD:EE:FF',
      staticIp: '192.168.100.254',
      boxPole: 'Pole 17 / Splitter 1:16 / Port 9',
      routerOwner: 'company',
      installationFee: 3500,
      securityDeposit: 5000,
      packageId: 'p1',
      packageName: 'Ultra Fiber Premium 100 Mbps Unlimited',
      monthlyFee: 12500,
      connectionDate: _today.subtract(const Duration(days: 300)),
      nextBillingDate: _today.add(Duration(days: dueInDays)),
      balance: balance,
      isSuspended: suspended,
      notes: 'Customer prefers evening visits. Router replaced in March.',
      createdAt: DateTime.now(),
    );

final _subs = [
  _sub('s1', dueInDays: 0, username: 'abdulrehman.qureshi.gulshan'),
  _sub('s2', dueInDays: -12),
  _sub('s3', dueInDays: 2, balance: 0),
  _sub('s4', dueInDays: 20, suspended: true),
];

final _payments = List.generate(
  4,
  (i) => Payment(
    id: 'pay-$i-0123456789',
    subscriberId: 's1',
    subscriberName: 'Muhammad Abdul Rehman Qureshi Siddiqui',
    subscriberUsername: 'abdulrehman.qureshi.gulshan',
    amount: 1250000,
    discount: 500,
    amountDue: 1300000,
    balanceAfter: 49500,
    method: i.isEven ? 'easypaisa' : 'bank',
    periodDate: _today,
    nextBillingDate: _today.add(const Duration(days: 30)),
    note: 'Paid partially, rest next week',
    paidAt: DateTime.now(),
  ),
);

const _templates = [
  SmsTemplate(
    id: 't1',
    title: 'Monthly bill reminder for all fiber customers in Gulshan',
    body: 'Assalam o Alaikum {name}, your internet bill of {amount} is due on {date}. Package: {package}. – {company}',
  ),
  SmsTemplate(id: 't2', title: 'Payment received', body: 'Shukriya {name}! {amount} received.'),
];

const _profile = Profile(
  id: 'u1',
  companyName: 'Super Fast Fiber Internet Services (Pvt) Ltd',
  companyPhone: '0300-1112223',
  companyAddress: 'Office 5, Main Boulevard, Lahore',
  reminderDays: 2,
);

final _packages = [
  const Package(id: 'p1', name: 'Ultra Fiber Premium Unlimited', speedMbps: 100, price: 12500, isActive: true),
  const Package(id: 'p2', name: 'Basic Home', speedMbps: 10, price: 2500, isActive: false),
];

final _stats = DashboardStats(
  total: 1204,
  active: 1010,
  dueSoon: 120,
  expired: 64,
  suspended: 10,
  receivable: 12500000,
  receivedThisMonth: 98765432,
  upcoming: _subs.take(3).toList(),
);

// ───────────── Harness ─────────────

late SharedPreferences _prefs;

Future<void> _pump(WidgetTester tester, Widget home, AppLang lang, {double scale = 3.1}) async {
  tester.view.physicalSize = const Size(360 * 3, 2600 * 3); // small phone, tall so long lists render
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      sharedPrefsProvider.overrideWithValue(_prefs),
      supabaseProvider.overrideWithValue(SupabaseClient(
        'https://example.supabase.co',
        'test-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      )),
      profileProvider.overrideWith((_) async => _profile),
      packagesProvider.overrideWith((_) async => _packages),
      subscribersProvider.overrideWith((_) async => _subs),
      subscriberProvider.overrideWith((_, id) async => _subs.firstWhere((s) => s.id == id)),
      subscriberPaymentsProvider.overrideWith((_, _) async => _payments),
      dashboardProvider.overrideWith((_) async => _stats),
      ledgerPaymentsProvider.overrideWith((_, _) async => _payments),
      smsTemplatesProvider.overrideWith((_) async => _templates),
    ],
    child: MaterialApp(
      theme: buildTheme(Brightness.light),
      locale: lang.locale,
      supportedLocales: const [Locale('en'), Locale('ur')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          // Same clamp as main.dart, fed the phone's largest accessibility size.
          data: mq.copyWith(textScaler: TextScaler.linear(scale).clamp(minScaleFactor: 0.9, maxScaleFactor: 1.3)),
          child: TrScope(tr: Tr(lang), child: child!),
        );
      },
      home: home,
    ),
  ));
  await tester.pumpAndSettle();
}

void _expectNoLayoutErrors(WidgetTester tester) {
  final e = tester.takeException();
  expect(e, isNull, reason: 'Layout error: $e');
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    _prefs = await SharedPreferences.getInstance();
  });

  for (final lang in [AppLang.en, AppLang.ur, AppLang.roman]) {
    group('${lang.englishName} @ max text size', () {
      testWidgets('Login', (t) async {
        await _pump(t, const LoginScreen(), lang);
        _expectNoLayoutErrors(t);
      });

      testWidgets('Dashboard', (t) async {
        await _pump(t, const DashboardScreen(), lang);
        _expectNoLayoutErrors(t);
      });

      testWidgets('All users', (t) async {
        await _pump(t, const UsersScreen(), lang);
        _expectNoLayoutErrors(t);
      });

      testWidgets('User detail', (t) async {
        await _pump(t, const UserDetailScreen(id: 's1'), lang);
        _expectNoLayoutErrors(t);
      });

      testWidgets('User detail (no username, suspended)', (t) async {
        await _pump(t, const UserDetailScreen(id: 's4'), lang);
        _expectNoLayoutErrors(t);
      });

      testWidgets('Add user – every step', (t) async {
        await _pump(t, const UserFormScreen(), lang);
        _expectNoLayoutErrors(t);
        final tr = Tr(lang);
        for (final step in [tr.cnicAndPhoto, tr.connection, tr.packageBilling]) {
          await t.tap(find.text(step).first);
          await t.pumpAndSettle();
          _expectNoLayoutErrors(t);
        }
      });

      testWidgets('Edit user', (t) async {
        await _pump(t, const UserFormScreen(editId: 's1'), lang);
        await t.pumpAndSettle();
        _expectNoLayoutErrors(t);
      });

      testWidgets('Collect payment sheet', (t) async {
        await _pump(
          t,
          Scaffold(
            body: Builder(
              builder: (c) => TextButton(onPressed: () => showCollectPaymentSheet(c, _subs[1]), child: const Text('open')),
            ),
          ),
          lang,
        );
        await t.tap(find.text('open'));
        await t.pumpAndSettle();
        _expectNoLayoutErrors(t);
      });

      testWidgets('Calendar (month + selected day)', (t) async {
        await _pump(t, const CalendarScreen(), lang);
        _expectNoLayoutErrors(t);
        // Open a day that has an overdue bill and one with a renewal.
        for (final day in ['${DateTime.now().subtract(const Duration(days: 12)).day}', '${DateTime.now().add(const Duration(days: 2)).day}']) {
          await t.tap(find.text(day).first);
          await t.pumpAndSettle();
          _expectNoLayoutErrors(t);
        }
      });

      testWidgets('Ledger', (t) async {
        await _pump(t, const LedgerScreen(), lang);
        _expectNoLayoutErrors(t);
      });

      testWidgets('Settings', (t) async {
        await _pump(t, const SettingsScreen(), lang);
        _expectNoLayoutErrors(t);
      });

      testWidgets('SMS templates list', (t) async {
        await _pump(t, const SmsTemplatesScreen(), lang);
        _expectNoLayoutErrors(t);
      });

      testWidgets('SMS template editor (new + edit)', (t) async {
        await _pump(t, const SmsTemplateEditor(), lang);
        _expectNoLayoutErrors(t);
        await _pump(t, const SmsTemplateEditor(template: SmsTemplate(id: 't1', title: 'Reminder', body: 'Hi {name}, {amount} due {date} – {company}')), lang);
        _expectNoLayoutErrors(t);
      });

      testWidgets('Packages', (t) async {
        await _pump(t, const PackagesScreen(), lang);
        _expectNoLayoutErrors(t);
        await t.tap(find.text(Tr(lang).newPackage));
        await t.pumpAndSettle();
        _expectNoLayoutErrors(t);
      });

      testWidgets('Bottom navigation bar', (t) async {
        final router = GoRouter(routes: [
          StatefulShellRoute.indexedStack(
            builder: (_, _, shell) => HomeShell(shell: shell),
            branches: [
              for (final p in ['/a', '/b', '/c', '/d'])
                StatefulShellBranch(routes: [GoRoute(path: p, builder: (_, _) => const SizedBox())]),
            ],
          ),
        ], initialLocation: '/a');
        await _pump(t, Router.withConfig(config: router), lang);
        _expectNoLayoutErrors(t);
      });
    });
  }
}
