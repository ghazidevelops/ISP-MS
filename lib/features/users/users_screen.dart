import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/billing.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../../l10n/strings.dart';

class UsersFilter {
  UsersFilter({this.query = '', this.status});
  final String query;
  final SubscriberStatus? status;
}

class UsersFilterNotifier extends Notifier<UsersFilter> {
  @override
  UsersFilter build() => UsersFilter();
  void setQuery(String q) => state = UsersFilter(query: q, status: state.status);
  void setStatus(SubscriberStatus? s) => state = UsersFilter(query: state.query, status: s);
}

final usersFilterProvider = NotifierProvider<UsersFilterNotifier, UsersFilter>(UsersFilterNotifier.new);

class UsersScreen extends ConsumerWidget {
  const UsersScreen({super.key});

  bool _matches(Subscriber s, String q) {
    if (q.isEmpty) return true;
    final needle = q.toLowerCase();
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return s.fullName.toLowerCase().contains(needle) ||
        (s.pppoeUsername?.toLowerCase().contains(needle) ?? false) ||
        (s.area?.toLowerCase().contains(needle) ?? false) ||
        (digits.length >= 3 &&
            (s.phone.replaceAll('-', '').contains(digits) || s.cnic.replaceAll('-', '').contains(digits)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subs = ref.watch(subscribersProvider);
    final filter = ref.watch(usersFilterProvider);
    final reminderDays = ref.watch(profileProvider).value?.reminderDays ?? 2;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t.allUsers),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(108),
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(children: [
              TextField(
                decoration: InputDecoration(
                  hintText: context.t.searchHint,
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                ),
                onChanged: ref.read(usersFilterProvider.notifier).setQuery,
              ),
              SizedBox(height: 8),
              SizedBox(
                height: 36,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  _chip(ref, null, context.t.all, filter.status),
                  for (final s in SubscriberStatus.values) _chip(ref, s, s.label(context.t), filter.status),
                ]),
              ),
            ]),
          ),
        ),
      ),
      body: subs.when(
        loading: () => Center(child: CircularProgressIndicator()),
        error: (e, _) => AsyncErrorView(e, onRetry: () => refreshAll(ref)),
        data: (list) {
          final filtered = list
              .where((s) => filter.status == null || s.status(reminderDays) == filter.status)
              .where((s) => _matches(s, filter.query))
              .toList();
          return RefreshIndicator(
            onRefresh: () async {
              refreshAll(ref);
              await ref.read(subscribersProvider.future);
            },
            child: filtered.isEmpty
                ? ListView(children: [
                    Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: Text(list.isEmpty ? context.t.noUsersYet : context.t.noMatches)),
                    ),
                  ])
                : ListView.separated(
                    padding: EdgeInsets.only(bottom: 96),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => Divider(height: 1),
                    itemBuilder: (_, i) {
                      final s = filtered[i];
                      final status = s.status(reminderDays);
                      return ListTile(
                        onTap: () => context.push('/user/${s.id}'),
                        leading: CircleAvatar(
                          backgroundColor: status.color.withValues(alpha: 0.15),
                          child: Text(s.fullName.isEmpty ? '?' : s.fullName[0].toUpperCase(),
                              style: TextStyle(color: status.color, fontWeight: FontWeight.bold)),
                        ),
                        title: Text(s.fullName),
                        subtitle: Text('${s.displayId} • ${s.packageName ?? context.t.noPackage}\n'
                            '${context.t.billOn(fmtDate(s.nextBillingDate), rs(s.amountDue))}'),
                        isThreeLine: true,
                        trailing: StatusChip(status),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }

  Widget _chip(WidgetRef ref, SubscriberStatus? s, String label, SubscriberStatus? selected) => Padding(
        padding: EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected == s,
          onSelected: (_) => ref.read(usersFilterProvider.notifier).setStatus(s),
        ),
      );
}
