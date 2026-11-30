import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../core/billing.dart';
import '../core/formatters.dart';
import '../models/models.dart';

/// Builds PDF / Excel reports and payment receipts, then opens the share sheet.
class ExportService {
  static Future<File> _save(String name, List<int> bytes) async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  static Future<void> _share(File f, String text) =>
      SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: text));

  static String _stamp() {
    final n = DateTime.now();
    return '${isoDate(n)}_${n.hour.toString().padLeft(2, '0')}${n.minute.toString().padLeft(2, '0')}';
  }

  // ───────────── Excel report ─────────────
  static Future<void> excelReport({
    required Profile profile,
    required List<Subscriber> subscribers,
    required List<Payment> payments,
    required String periodLabel,
  }) async {
    final x = Excel.createExcel();
    final users = x['Users'];
    users.appendRow([
      'Name', 'Father/Husband', 'CNIC', 'Phone', 'Username', 'Package', 'Monthly fee',
      'Balance', 'Amount due', 'Connection date', 'Next bill', 'Status', 'Area', 'City', 'Address',
    ].map((e) => TextCellValue(e)).toList());
    for (final s in subscribers) {
      users.appendRow([
        TextCellValue(s.fullName), TextCellValue(s.fatherName ?? ''), TextCellValue(s.cnic),
        TextCellValue(s.phone), TextCellValue(s.pppoeUsername ?? ''), TextCellValue(s.packageName ?? ''),
        DoubleCellValue(s.monthlyFee), DoubleCellValue(s.balance), DoubleCellValue(s.amountDue),
        TextCellValue(fmtDate(s.connectionDate)), TextCellValue(fmtDate(s.nextBillingDate)),
        TextCellValue(_statusLabel(s.status(profile.reminderDays))),
        TextCellValue(s.area ?? ''), TextCellValue(s.city ?? ''), TextCellValue(s.address ?? ''),
      ]);
    }

    final pays = x['Payments'];
    pays.appendRow(['Date', 'Name', 'Username', 'Bill date', 'Due', 'Discount', 'Received',
      'Balance after', 'Method', 'Next bill', 'Note'].map((e) => TextCellValue(e)).toList());
    for (final p in payments) {
      pays.appendRow([
        TextCellValue(fmtDateTime(p.paidAt)), TextCellValue(p.subscriberName ?? ''),
        TextCellValue(p.subscriberUsername ?? ''), TextCellValue(fmtDate(p.periodDate)),
        DoubleCellValue(p.amountDue), DoubleCellValue(p.discount), DoubleCellValue(p.amount),
        DoubleCellValue(p.balanceAfter), TextCellValue(paymentMethods[p.method] ?? p.method),
        TextCellValue(fmtDate(p.nextBillingDate)), TextCellValue(p.note ?? ''),
      ]);
    }
    x.delete('Sheet1');
    final f = await _save('IMS_report_${_stamp()}.xlsx', x.encode()!);
    await _share(f, '${profile.companyName} report – $periodLabel');
  }

  // ───────────── PDF report ─────────────
  static Future<void> pdfReport({
    required Profile profile,
    required List<Subscriber> subscribers,
    required List<Payment> payments,
    required String periodLabel,
  }) async {
    final received = payments.fold(0.0, (a, p) => a + p.amount);
    final outstanding = subscribers
        .where((s) => !s.isSuspended && s.status(profile.reminderDays) == SubscriberStatus.expired)
        .fold(0.0, (a, s) => a + s.amountDue);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(24),
      header: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(profile.companyName, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.Text('Report: $periodLabel   •   Generated ${fmtDateTime(DateTime.now())}'),
        pw.SizedBox(height: 8),
      ]),
      build: (_) => [
        pw.Row(children: [
          _pdfStat('Connections', '${subscribers.length}'),
          _pdfStat('Received ($periodLabel)', rs(received)),
          _pdfStat('Outstanding (expired)', rs(outstanding)),
        ]),
        pw.SizedBox(height: 16),
        pw.Text('Payments', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headers: ['Date', 'Name', 'Username', 'Due', 'Discount', 'Received', 'Balance', 'Method', 'Next bill'],
          data: payments.map((p) => [
                fmtDate(p.paidAt.toLocal()), p.subscriberName ?? '', p.subscriberUsername ?? '',
                rs(p.amountDue), rs(p.discount), rs(p.amount), rs(p.balanceAfter),
                paymentMethods[p.method] ?? p.method, fmtDate(p.nextBillingDate),
              ]).toList(),
        ),
        pw.SizedBox(height: 16),
        pw.Text('Users', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
          cellStyle: const pw.TextStyle(fontSize: 9),
          headers: ['Name', 'CNIC', 'Phone', 'Username', 'Package', 'Fee', 'Due', 'Next bill', 'Status'],
          data: subscribers.map((s) => [
                s.fullName, s.cnic, s.phone, s.pppoeUsername ?? '', s.packageName ?? '',
                rs(s.monthlyFee), rs(s.amountDue), fmtDate(s.nextBillingDate),
                _statusLabel(s.status(profile.reminderDays)),
              ]).toList(),
        ),
      ],
    ));
    final f = await _save('IMS_report_${_stamp()}.pdf', await doc.save());
    await _share(f, '${profile.companyName} report – $periodLabel');
  }

  // ───────────── Receipt ─────────────
  static Future<void> receipt({
    required Profile profile,
    required Subscriber subscriber,
    required Payment payment,
  }) async {
    final doc = pw.Document();
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a5,
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(profile.companyName, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        if (profile.companyPhone != null) pw.Text(profile.companyPhone!),
        if (profile.companyAddress != null) pw.Text(profile.companyAddress!),
        pw.Divider(),
        pw.Text('PAYMENT RECEIPT', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        _row('Receipt #', payment.id.substring(0, 8).toUpperCase()),
        _row('Date', fmtDateTime(payment.paidAt)),
        _row('Customer', subscriber.fullName),
        if (subscriber.pppoeUsername != null) _row('Username', subscriber.pppoeUsername!),
        _row('Package', subscriber.packageName ?? '-'),
        _row('Bill date', fmtDate(payment.periodDate)),
        pw.Divider(),
        _row('Amount due', rs(payment.amountDue)),
        if (payment.discount > 0) _row('Discount', rs(payment.discount)),
        _row('Received', rs(payment.amount), bold: true),
        _row('Remaining balance', rs(payment.balanceAfter)),
        _row('Method', paymentMethods[payment.method] ?? payment.method),
        pw.Divider(),
        _row('Next billing date', fmtDate(payment.nextBillingDate), bold: true),
        pw.Spacer(),
        pw.Center(child: pw.Text('Thank you!')),
      ]),
    ));
    final f = await _save('receipt_${subscriber.displayId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '')}_${isoDate(payment.paidAt)}.pdf', await doc.save());
    await _share(f, 'Payment receipt – ${subscriber.fullName}');
  }

  static pw.Widget _row(String k, String v, {bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Text(k),
          pw.Text(v, style: bold ? pw.TextStyle(fontWeight: pw.FontWeight.bold) : null),
        ]),
      );

  static pw.Widget _pdfStat(String label, String value) => pw.Expanded(
        child: pw.Container(
          margin: const pw.EdgeInsets.only(right: 8),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey400)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 9)),
            pw.Text(value, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          ]),
        ),
      );

  static String _statusLabel(SubscriberStatus s) => switch (s) {
        SubscriberStatus.active => 'Active',
        SubscriberStatus.dueSoon => 'Due soon',
        SubscriberStatus.expired => 'Expired',
        SubscriberStatus.suspended => 'Suspended',
      };
}
