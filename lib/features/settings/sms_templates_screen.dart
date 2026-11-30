import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/sms_template.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../services/sms.dart';
import '../../widgets/common.dart';

/// Settings → SMS templates: list, create, edit and delete.
class SmsTemplatesScreen extends ConsumerWidget {
  const SmsTemplatesScreen({super.key});

  void _open(BuildContext context, [SmsTemplate? tpl]) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => SmsTemplateEditor(template: tpl)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(smsTemplatesProvider);
    final company = ref.watch(profileProvider).value?.companyName ?? '';
    return Scaffold(
      appBar: AppBar(title: Text(context.t.smsTemplates)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(context),
        icon: const Icon(Icons.add),
        label: Text(context.t.newTemplate),
      ),
      body: templates.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => AsyncErrorView(e, onRetry: () => ref.invalidate(smsTemplatesProvider)),
        data: (list) => list.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(context.t.noTemplates, textAlign: TextAlign.center),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final tpl = list[i];
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      leading: const Icon(Icons.sms_outlined),
                      title: Text(tpl.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        renderSmsTemplate(tpl.body, sampleSmsValues(company)),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _open(context, tpl),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// Full-page editor with placeholder chips and a live preview.
class SmsTemplateEditor extends ConsumerStatefulWidget {
  const SmsTemplateEditor({super.key, this.template});
  final SmsTemplate? template;

  @override
  ConsumerState<SmsTemplateEditor> createState() => _SmsTemplateEditorState();
}

class _SmsTemplateEditorState extends ConsumerState<SmsTemplateEditor> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.template?.title ?? '');
  late final _body = TextEditingController(text: widget.template?.body ?? '');
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _body.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  /// Inserts `{key}` at the cursor (or appends if the field isn't focused).
  void _insert(String key) {
    final text = _body.text;
    final sel = _body.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final token = '{$key}';
    _body.value = TextEditingValue(
      text: text.replaceRange(start, end, token),
      selection: TextSelection.collapsed(offset: start + token.length),
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(repoProvider).saveSmsTemplate(
            id: widget.template?.id,
            title: _title.text.trim(),
            body: _body.text.trim(),
          );
      ref.invalidate(smsTemplatesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, context.t.failed(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final t = context.t;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.deleteTemplateQ),
        content: Text(widget.template!.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(t.delete)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(repoProvider).deleteSmsTemplate(widget.template!.id);
      ref.invalidate(smsTemplatesProvider);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, context.t.failed(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final company = ref.watch(profileProvider).value?.companyName ?? '';
    final preview = renderSmsTemplate(_body.text, sampleSmsValues(company));
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.template == null ? t.newTemplate : t.editTemplate),
        actions: [
          if (widget.template != null)
            IconButton(icon: const Icon(Icons.delete_outline), tooltip: t.delete, onPressed: _delete),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            TextFormField(
              controller: _title,
              decoration: InputDecoration(labelText: t.templateName, hintText: t.templateNameHint),
              validator: (v) => (v == null || v.trim().isEmpty) ? t.required : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _body,
              minLines: 5,
              maxLines: 12,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(labelText: t.message, alignLabelWithHint: true),
              validator: (v) => (v == null || v.trim().isEmpty) ? t.required : null,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                t.characters(preview.length, smsParts(preview)),
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.end,
              ),
            ),
            if (_body.text.trim().isEmpty)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => _body.text = t.defaultTemplateBody,
                  icon: const Icon(Icons.auto_fix_high),
                  label: Text(t.useDefaultText),
                ),
              ),
            const SizedBox(height: 12),
            Text(t.insertDetails, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final key in smsPlaceholders)
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: Text(t.placeholderLabel(key)),
                    onPressed: () => _insert(key),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text(t.preview, style: Theme.of(context).textTheme.labelLarge),
            Text(t.previewNote, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(preview.isEmpty ? '—' : preview),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _busy ? null : _save,
              icon: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check),
              label: Text(t.save),
            ),
          ],
        ),
      ),
    );
  }
}
