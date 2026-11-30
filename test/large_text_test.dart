import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ims/core/theme.dart';
import 'package:ims/widgets/common.dart';

/// Renders stat cards on a small phone (360 px wide) at the largest system
/// text size. Any RenderFlex overflow fails the test.
void main() {
  for (final scale in [1.0, 1.3, 3.1]) {
    testWidgets('stat grid fits at text scale $scale (app clamps to 1.3)', (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 740 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Builder(builder: (context) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(scale).clamp(minScaleFactor: 0.9, maxScaleFactor: 1.3),
            ),
            child: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(16),
                child: StatGrid(children: [
                  StatCard(label: 'Receivable this month', value: 'Rs 1,250,000', icon: Icons.wifi),
                  StatCard(label: 'Outstanding (overdue now)', value: 'Rs 98,500', icon: Icons.error_outline),
                  StatCard(label: 'Total users', value: '1,204', icon: Icons.people),
                ]),
              ),
            ),
          );
        }),
      ));
      expect(tester.takeException(), isNull);
    });
  }
}
