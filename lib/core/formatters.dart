import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

final _rs = NumberFormat.decimalPattern('en_PK');
String rs(num v) => 'Rs ${_rs.format(v.round())}';

final _d = DateFormat('d MMM yyyy');
String fmtDate(DateTime d) => _d.format(d);
final _dt = DateFormat('d MMM yyyy, h:mm a');
String fmtDateTime(DateTime d) => _dt.format(d.toLocal());

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final cnicRegex = RegExp(r'^\d{5}-\d{7}-\d$');
final pkMobileRegex = RegExp(r'^03\d{2}-?\d{7}$');

/// Converts 03001234567 → 923001234567 for WhatsApp/SMS links.
String toIntlPk(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('92')) return digits;
  if (digits.startsWith('0')) return '92${digits.substring(1)}';
  return digits;
}

/// Inserts dashes as the user types: 12345-1234567-1
class CnicInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final capped = digits.length > 13 ? digits.substring(0, 13) : digits;
    final b = StringBuffer();
    for (var i = 0; i < capped.length; i++) {
      if (i == 5 || i == 12) b.write('-');
      b.write(capped[i]);
    }
    final s = b.toString();
    return TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));
  }
}

/// 03001234567 → 0300-1234567
class PkPhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final capped = digits.length > 11 ? digits.substring(0, 11) : digits;
    final s = capped.length > 4 ? '${capped.substring(0, 4)}-${capped.substring(4)}' : capped;
    return TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));
  }
}
