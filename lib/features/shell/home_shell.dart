import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../l10n/strings.dart';

/// Bottom bar: Dashboard | Users | [ + Add ] | Ledger | Settings
/// The centre Add button is larger and uses the primary colour.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: shell,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: SizedBox(
        width: 68,
        height: 68,
        child: FloatingActionButton(
          heroTag: 'add-user',
          tooltip: context.t.addNewUser,
          shape: CircleBorder(),
          backgroundColor: cs.tertiary,
          foregroundColor: cs.onTertiary,
          elevation: 6,
          onPressed: () => context.push('/user/new'),
          child: Icon(Icons.person_add_alt_1, size: 32),
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        shape: CircularNotchedRectangle(),
        notchMargin: 8,
        padding: EdgeInsets.zero,
        height: 68,
        child: Row(children: [
          _item(context, 0, Icons.dashboard_outlined, Icons.dashboard, context.t.dashboard),
          _item(context, 1, Icons.people_outline, Icons.people, context.t.users),
          SizedBox(width: 76),
          _item(context, 2, Icons.calendar_month_outlined, Icons.calendar_month, context.t.calendar),
          _item(context, 3, Icons.receipt_long_outlined, Icons.receipt_long, context.t.ledger),
        ]),
      ),
    );
  }

  Widget _item(BuildContext context, int i, IconData icon, IconData activeIcon, String label) {
    final selected = shell.currentIndex == i;
    final cs = Theme.of(context).colorScheme;
    final color = selected ? cs.primary : cs.onSurfaceVariant;
    return Expanded(
      child: InkWell(
        onTap: () => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(selected ? activeIcon : icon, color: color),
          SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(label,
                  maxLines: 1,
                  style: TextStyle(fontSize: 11, color: color, fontWeight: selected ? FontWeight.w600 : null)),
            ),
          ),
        ]),
      ),
    );
  }
}
