/// Placeholder rendering for owner-defined SMS templates. Pure Dart so it can
/// be unit-tested; keep the keys in sync with the chips on the template editor.
library;

/// Placeholder keys, in the order shown on the editor.
const smsPlaceholders = [
  'name',
  'amount',
  'date',
  'fee',
  'balance',
  'package',
  'username',
  'phone',
  'company',
];

/// Replaces every `{key}` in [body] with its value. Unknown placeholders are
/// left as-is so a typo is visible in the preview rather than silently removed.
String renderSmsTemplate(String body, Map<String, String> values) =>
    body.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => values[m.group(1)] ?? m.group(0)!);
