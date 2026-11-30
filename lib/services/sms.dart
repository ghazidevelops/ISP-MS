import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/formatters.dart';
import '../core/sms_template.dart';
import '../l10n/strings.dart';
import '../models/models.dart';

/// Values substituted into `{placeholders}` for a given customer.
Map<String, String> smsValuesFor(Subscriber s, String company) => {
      'name': s.fullName,
      'amount': rs(s.amountDue),
      'date': fmtDate(s.nextBillingDate),
      'fee': rs(s.monthlyFee),
      'balance': rs(s.balance),
      'package': s.packageName ?? '',
      'username': s.pppoeUsername ?? '',
      'phone': s.phone,
      'company': company,
    };

/// Sample values for the editor preview.
Map<String, String> sampleSmsValues(String company) => {
      'name': 'Ali Khan',
      'amount': rs(2500),
      'date': fmtDate(DateTime.now().add(const Duration(days: 2))),
      'fee': rs(2500),
      'balance': rs(0),
      'package': 'Basic 10 Mbps',
      'username': 'ali.khan',
      'phone': '0300-1234567',
      'company': company,
    };

/// Number of SMS parts the carrier will bill. Urdu (non-GSM text) fits 70
/// characters per SMS instead of 160.
int smsParts(String text) {
  final unicode = text.runes.any((r) => r > 0x7E);
  final single = unicode ? 70 : 160, multi = unicode ? 67 : 153;
  if (text.length <= single) return 1;
  return (text.length / multi).ceil();
}

/// Opens the phone's SMS app with [body] filled in for [phone].
Future<void> openSms(String phone, String body) => launchUrl(
      Uri(scheme: 'sms', path: phone.replaceAll(RegExp(r'[^0-9+]'), ''), queryParameters: {'body': body}),
    );

/// Picks a template (if there is more than one) and opens the SMS app.
/// With no templates saved, the built-in reminder in the current language is used.
Future<void> sendSmsToSubscriber(
  BuildContext context, {
  required Subscriber subscriber,
  required String company,
  required List<SmsTemplate> templates,
}) async {
  final t = context.t;
  final values = smsValuesFor(subscriber, company);
  String? body;
  if (templates.isEmpty) {
    body = renderSmsTemplate(t.defaultTemplateBody, values);
  } else if (templates.length == 1) {
    body = renderSmsTemplate(templates.first.body, values);
  } else {
    body = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.7),
          child: ListView(shrinkWrap: true, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(t.chooseTemplate, style: Theme.of(c).textTheme.titleMedium),
            ),
            for (final tpl in templates)
              ListTile(
                leading: const Icon(Icons.sms_outlined),
                title: Text(tpl.title),
                subtitle: Text(renderSmsTemplate(tpl.body, values), maxLines: 2, overflow: TextOverflow.ellipsis),
                onTap: () => Navigator.pop(c, renderSmsTemplate(tpl.body, values)),
              ),
          ]),
        ),
      ),
    );
  }
  if (body != null) await openSms(subscriber.phone, body);
}
