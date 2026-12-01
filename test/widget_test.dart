import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_charts/main.dart';
import 'package:smart_charts/core/data_engine.dart';
import 'package:smart_charts/state/chart_state.dart';
import 'package:smart_charts/ui/chart_view.dart';

void main() {
  testWidgets('Home shows import entry point', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SmartChartsApp()));
    expect(find.text('Upload file'), findsOneWidget);
  });
  testWidgets('Lines render zero, negative and positive data', (tester) async {
    for (final kind in ['line']) {
      for (final values in [
        ['0', '0'],
        ['-10', '-20'],
        ['10', '30'],
      ]) {
        final data = buildDataSet(
          RawTable('sample', [
            ['Item', 'Amount'],
            ['A', values[0]],
            ['B', values[1]],
          ], 0),
          0,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ChartView(
                  state: ChartState(
                    data: data,
                    x: 0,
                    ys: {1},
                    selected: {'A', 'B'},
                    kind: kind,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
  });
}
