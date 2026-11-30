import 'package:flutter_test/flutter_test.dart';
import 'package:ims/core/sms_template.dart';
import 'package:ims/services/sms.dart';

void main() {
  test('fills known placeholders and keeps unknown ones visible', () {
    expect(
      renderSmsTemplate('Hi {name}, pay {amount} by {date}. {oops}', {'name': 'Ali', 'amount': 'Rs 2,500', 'date': '15 Nov 2026'}),
      'Hi Ali, pay Rs 2,500 by 15 Nov 2026. {oops}',
    );
  });

  test('repeated placeholders are all replaced', () {
    expect(renderSmsTemplate('{name} {name}', {'name': 'Sara'}), 'Sara Sara');
  });

  test('SMS part counting: 160 Latin / 70 Urdu per message', () {
    expect(smsParts('a' * 160), 1);
    expect(smsParts('a' * 161), 2);
    expect(smsParts('س' * 70), 1);
    expect(smsParts('س' * 71), 2);
  });
}
