import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/strings.dart';

Future<void> showLanguagePicker(BuildContext context, WidgetRef ref) async {
  final current = ref.read(languageProvider);
  final picked = await showModalBottomSheet<AppLang>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(context.t.language, style: Theme.of(c).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final l in AppLang.values)
          ListTile(
            title: Text(l.nativeName),
            subtitle: l.nativeName == l.englishName ? null : Text(l.englishName),
            trailing: l == current ? Icon(Icons.check_circle, color: Theme.of(c).colorScheme.primary) : null,
            onTap: () => Navigator.pop(c, l),
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (picked != null) ref.read(languageProvider.notifier).set(picked);
}

/// Settings row: "Language — اردو".
class LanguageTile extends ConsumerWidget {
  const LanguageTile({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(languageProvider);
    return ListTile(
      leading: const Icon(Icons.translate),
      title: Text(context.t.language),
      subtitle: Text(lang.nativeName),
      onTap: () => showLanguagePicker(context, ref),
    );
  }
}

/// Compact app-bar button (used on the login screen).
class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton.icon(
        onPressed: () => showLanguagePicker(context, ref),
        icon: const Icon(Icons.translate, size: 18),
        label: Text(ref.watch(languageProvider).nativeName),
      );
}
